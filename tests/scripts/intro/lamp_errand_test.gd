extends GameTestSuite
## What the note on screen says while there is a lamp to buy (#849).

const LampErrand = preload("res://scripts/intro/lamp_errand.gd")


func test_the_note_says_how_many_coins_short_you_are() -> void:
	var price: int = LampErrand.price()
	assert_int(price).is_greater(0)
	for coins: int in price:
		assert_str(LampErrand.objective(coins)).contains(str(price - coins))
	for coins: int in [price, price + 5]:
		assert_str(LampErrand.objective(coins)).not_contains("more")
