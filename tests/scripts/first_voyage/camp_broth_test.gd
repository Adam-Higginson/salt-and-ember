extends GameTestSuite

const Broth = preload("res://scripts/first_voyage/camp_broth.gd")


func test_partial_preparation_survives_a_save() -> void:
	var food := Broth.new()
	food.slide_in()
	assert_bool(food.heating).is_false()
	food.cut()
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
