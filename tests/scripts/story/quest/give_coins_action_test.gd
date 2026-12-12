extends GameTestSuite
## Tests for GiveCoinsAction.


func test_it_puts_coins_in_the_purse() -> void:
	Game.pockets.reset()
	var action: GiveCoinsAction = GiveCoinsAction.new()
	action.amount = 4

	action.perform(QuestContext.new())

	assert_int(Game.pockets.coins).is_equal(4)
	Game.pockets.reset()


func test_an_amount_under_one_is_a_problem() -> void:
	var action: GiveCoinsAction = GiveCoinsAction.new()
	action.amount = 0

	assert_array(action.problems(null, StoryRegistry.load_default())).is_not_empty()
