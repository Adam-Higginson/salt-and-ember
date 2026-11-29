extends GameTestSuite
## Tests for Pockets, what you carry that survives the sea (#301).


func test_a_keepsake_goes_in_once() -> void:
	var pockets: Pockets = Pockets.new()

	assert_bool(pockets.keep(&"shell")).is_true()
	assert_bool(pockets.keep(&"shell")).is_false()

	assert_bool(pockets.has(&"shell")).is_true()
	assert_array(pockets.keepsakes()).contains_exactly([&"shell"])


func test_it_says_when_something_goes_in() -> void:
	var pockets: Pockets = Pockets.new()
	var seen: Array[StringName] = []
	pockets.kept.connect(func(id: StringName) -> void: seen.append(id))

	pockets.keep(&"shell")
	pockets.keep(&"shell")

	assert_array(seen).contains_exactly([&"shell"])


func test_a_new_game_empties_the_pockets() -> void:
	var game: GameState = GameState.new()
	auto_free(game)
	game.pockets.keep(&"shell")

	game.new_game()

	assert_bool(game.pockets.has(&"shell")).is_false()


func test_pockets_are_saved_and_come_back() -> void:
	var pockets: Pockets = Pockets.new()
	pockets.keep(&"shell")

	assert_bool(SaveGame.write(SaveGame.capture(null, 1.0, null, PlayerLook.Body.BOY,
			pockets))).is_true()
	var other: Pockets = Pockets.new()
	other.keep(&"stale")
	SaveGame.restore(SaveGame.read(), null, null, null, other)

	assert_bool(other.has(&"shell")).is_true()
	assert_bool(other.has(&"stale")).is_false()


func test_a_save_from_before_pockets_still_loads() -> void:
	var old: Dictionary = SaveGame.capture(null, 1.0)
	old.erase("pockets")
	assert_bool(SaveGame.write(old)).is_true()
	var pockets: Pockets = Pockets.new()

	SaveGame.restore(SaveGame.read(), null, null, null, pockets)

	assert_array(pockets.keepsakes()).is_empty()
