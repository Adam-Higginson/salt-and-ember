extends GameTestSuite

const Broth = preload("res://scripts/first_voyage/camp_broth.gd")


func test_partial_preparation_survives_a_save() -> void:
	var food := Broth.new()
	var dry := Broth.new()
	dry.slide_in()
	assert_bool(dry.heating).is_false()
	food.cut()
	assert_int(food.cuts).is_equal(1)
	var again := Broth.new()
	again.restore(food.snapshot())
	assert_int(again.cuts).is_equal(food.cuts)
	for i: int in int(Broth.CUTS.amount):
		again.cut()
	again.pour(0.4)
	var last := Broth.new()
	last.restore(again.snapshot())
	last.pour(0.6)
	last.slide_in()
	assert_bool(last.heating).is_true()
	assert_int(last.serve()).is_zero()


func test_golden_finish_and_late_finish_both_feed_the_twins_once() -> void:
	var food := Broth.new()
	for i: int in int(Broth.CUTS.amount):
		food.cut()
	food.pour(1.0)
	food.slide_in()
	food.pan.tick(Broth.STOCK.amount)
	assert_bool(food.golden()).is_true()
	var later := Broth.new()
	later.restore(food.snapshot())
	later.pan.tick(Broth.PAN.golden_window + 1.0)
	assert_bool(later.golden()).is_false()
	var ordinary: int = later.serve()
	assert_int(ordinary).is_greater(0)
	assert_int(food.serve()).is_greater(ordinary)
	assert_int(food.serve()).is_zero()


func test_fish_can_wait_in_a_dry_pot_without_starting_or_duplicating() -> void:
	var food := Broth.new()
	food.slide_in()
	food.slide_in()
	food.cut()
	assert_int(food.cuts).is_zero()
	assert_bool(food.heating).is_false()
	assert_int(food.pan.get_contents().size()).is_equal(1)
	assert_bool(food.board.get_contents().is_empty()).is_true()
	food.pour(0.25)
	var again := Broth.new()
	again.restore(food.snapshot())
	assert_bool(again.fish_added).is_true()
	assert_bool(again.heating).is_false()
	again.pour(0.75)
	assert_bool(again.heating).is_true()
	again.pan.tick(Broth.STOCK.amount / 2.0)
	var later := Broth.new()
	later.restore(again.snapshot())
	assert_float(later.progress()).is_equal_approx(0.5, 0.001)
	later.pan.tick(Broth.STOCK.amount / 2.0)
	assert_bool(later.ready()).is_true()
	assert_int(later.serve()).is_greater(0)
	assert_int(later.serve()).is_zero()


func test_water_first_and_partial_cuts_survive_switching_and_loading() -> void:
	var food := Broth.new()
	food.pour(1.0)
	food.chop_thyme()
	food.cut()
	assert_bool(food.heating).is_false()
	var again := Broth.new()
	again.restore(food.snapshot())
	assert_int(again.cuts).is_equal(1)
	assert_int(again.herb_cuts).is_equal(1)
	assert_bool(again.seasoned).is_false()
	assert_float(again.water).is_equal(1.0)
	again.slide_in()
	again.chop_thyme()
	again.add_thyme()
	again.pan.tick(Broth.STOCK.amount)
	assert_bool(again.ready()).is_true()
	assert_str(again.dish_name()).is_not_equal(Broth.new().dish_name())
	var served := Broth.new()
	served.restore(again.snapshot())
	assert_bool(served.seasoned).is_true()
	assert_int(served.herb_cuts).is_equal(2)
	assert_int(served.serve()).is_greater(0)


func test_thyme_can_go_in_first_or_last_and_preparation_changes_the_taste() -> void:
	var whole := Broth.new()
	whole.add_thyme()
	whole.chop_thyme()
	assert_int(whole.herb_cuts).is_zero()
	var chopped := Broth.new()
	for food: Broth in [whole, chopped]:
		food.slide_in()
		food.pour(1.0)
		food.pan.tick(Broth.STOCK.amount)
	chopped.chop_thyme()
	chopped.add_thyme()
	assert_str(chopped.taste()).is_not_equal(whole.taste())
	assert_int(whole.serve()).is_greater(0)
	assert_int(chopped.serve()).is_greater(0)


func test_thyme_and_golden_timing_each_improve_the_right_bonus() -> void:
	for cuts: int in [0, 1, int(Broth.CUTS.amount)]:
		var plain := _finish(cuts, false, false)
		var thyme := _finish(cuts, true, false)
		var golden := _finish(cuts, false, true)
		var both := _finish(cuts, true, true)
		assert_int(thyme.strength()).is_greater(plain.strength())
		assert_int(golden.strength()).is_greater(plain.strength())
		assert_int(both.strength()).is_greater(maxi(thyme.strength(), golden.strength()))
		for result: Broth in [plain, thyme, golden, both]:
			assert_int(result.stars).is_greater(0)
			assert_bool(result.recovery_bonus() > 0).is_equal(cuts == 0)
			assert_bool(result.healing() > 0).is_equal(cuts == 1)
			assert_bool(result.swim_discount() > 0).is_equal(result.prepared())


func _finish(cuts: int, thyme: bool, golden: bool) -> Broth:
	var food := Broth.new()
	for step: int in cuts:
		food.cut()
	food.pour(1.0)
	food.slide_in()
	if thyme:
		food.add_thyme()
	food.pan.tick(Broth.STOCK.amount)
	if not golden:
		food.pan.tick(Broth.PAN.golden_window + 1.0)
	food.serve()
	return food


func test_known_variations_use_the_recipe_section_without_changing_the_original() -> void:
	var journal := Book.new()
	journal.pages.append(BookPage.new())
	var original: PackedStringArray = Broth.RECIPE.steps.duplicate()
	var variation: StringName = _finish(1, false, false).preparation()
	var known: Array[Recipe] = Broth.recipes([variation])
	preload("res://scripts/reading/recipe_notes.gd").append_known(journal, Game.dialogue, known)
	var reading := BookReading.new(journal)
	assert_bool(reading.flip_section()).is_true()
	assert_bool(reading.in_recipes()).is_true()
	assert_str(reading.left_page().heading).is_equal(Broth.RECIPE.title)
	assert_bool(reading.turn_forward()).is_true()
	assert_str(reading.left_page().heading).is_equal(ItemInstance.PREPARATIONS[variation])
	assert_bool(reading.flip_section()).is_true()
	assert_bool(reading.in_recipes()).is_false()
	assert_bool(Broth.RECIPE.steps == original).is_true()


func test_one_board_and_intentional_cuts_survive_returning_to_the_tray() -> void:
	var food := Broth.new()
	var fish: Item = NetFishing.HERRING
	food.slice(fish)
	assert_int(food.cuts).is_equal(0)
	assert_bool(food.place(fish, &"board")).is_true()
	assert_int(food.cuts).is_equal(0)
	assert_bool(food.place(Broth.THYME, &"board")).is_false()
	food.slice(Broth.THYME)
	assert_int(food.herb_cuts).is_equal(0)
	food.slice(fish)
	assert_bool(food.place(fish, &"tray")).is_true()
	assert_bool(food.place(Broth.THYME, &"board")).is_true()
	food.slice(Broth.THYME)
	var resumed := Broth.new()
	resumed.restore(food.snapshot())
	assert_object(resumed.on_board).is_same(Broth.THYME)
	assert_int(resumed.cuts).is_equal(1)
	assert_int(resumed.herb_cuts).is_equal(1)
	assert_bool(resumed.place(fish, &"pot")).is_true()
	assert_object(resumed.on_board).is_same(Broth.THYME)
	assert_bool(resumed.place(Broth.THYME, &"pot")).is_true()
	assert_object(resumed.on_board).is_null()


func test_water_never_goes_on_the_board_and_salt_only_counts_once_in_the_meal() -> void:
	var food := Broth.new()
	assert_bool(food.accepts(Broth.WATER, &"pot")).is_true()
	assert_bool(food.accepts(Broth.WATER, &"board")).is_false()
	assert_bool(food.accepts(Broth.SALT, &"board")).is_false()
	assert_bool(food.place(Broth.SALT, &"herring")).is_true()
	assert_bool(food.place(Broth.SALT, &"pot")).is_false()
	assert_bool(food.salted()).is_false()
	var resumed := Broth.new()
	resumed.restore(food.snapshot())
	assert_bool(resumed.available(Broth.SALT)).is_false()
	resumed.slide_in()
	assert_bool(resumed.salted()).is_true()
	resumed.pour(1.0)
	resumed.pan.tick(Broth.STOCK.amount)
	var plain := _finish(0, false, true)
	assert_int(resumed.serve()).is_equal(mini(ItemInstance.MAX_QUALITY, plain.stars + 1))
	assert_int(resumed.stars).is_equal(resumed.portion.quality)


func test_tending_and_technique_survive_a_break_without_duplicate_rewards() -> void:
	var food := Broth.new()
	food.pour(0.6, true)
	food.slide_in()
	food.stir(TAU, 2.0)
	assert_float(food.gentle_turn).is_zero()
	var again := Broth.new()
	again.restore(food.snapshot())
	again.pour(0.4)
	again.fuel = 1.0
	assert_float(again.tending(0.3, true)).is_greater(1.0)
	again.stir(TAU, 10.0)
	assert_bool(again.careful()).is_false()
	again.stir(-PI, 2.0)
	var saved := Broth.new()
	saved.restore(again.snapshot())
	assert_float(saved.tending(0.1, false)).is_greater(1.0)
	assert_float(saved.tending(9.0, false)).is_equal(1.0)
	assert_bool(saved.careful()).is_false()
	saved.stir(-PI, 2.0)
	assert_bool(saved.careful()).is_true()
	var plain := Broth.new()
	plain.slide_in()
	plain.pour(1.0)
	for pot: Broth in [plain, saved]:
		pot.pan.tick(30)
		pot.pan.tick(30)
		pot.serve()
	assert_int(saved.stars).is_equal(mini(ItemInstance.MAX_QUALITY, plain.stars + 1))


func test_motion_only_works_during_a_press_and_turns_in_both_directions() -> void:
	const Gesture = preload("res://scripts/first_voyage/cook_gesture.gd")
	var hand := Gesture.new()
	hand.start(Gesture.Tool.KNIFE)
	hand.move(Vector2.DOWN, Vector2.ZERO)
	hand.advance(1.0, Vector2.ZERO, 0)
	assert_float(hand.stroke).is_zero()
	hand.press(Vector2.ZERO)
	hand.move(Vector2.DOWN, Vector2.ZERO)
	hand.advance(0.3, Vector2.ZERO, 0)
	assert_float(hand.stroke).is_equal(1.0)
	hand.start(Gesture.Tool.JUG)
	hand.press(Vector2.ZERO)
	hand.move(Vector2.LEFT * 0.15, Vector2.ZERO)
	assert_float(hand.tilt).is_between(0.1, 0.9)
	hand.down = false
	hand.advance(0.02, Vector2.ZERO, 0)
	assert_float(hand.tilt).is_zero()
	for side: float in [-1.0, 1.0]:
		hand.start(Gesture.Tool.LADLE)
		hand.press(Vector2.RIGHT)
		hand.move(Vector2.DOWN * side, Vector2.DOWN * side)
		hand.advance(0.1, Vector2.ZERO, 0)
		assert_float(hand.speed * side).is_greater(0.0)
