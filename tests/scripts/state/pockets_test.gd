extends GameTestSuite
## Tests for Pockets, what you carry that survives the sea (#301).


func test_a_keepsake_goes_in_once() -> void:
	var pockets: Pockets = Pockets.new()

	assert_bool(pockets.add(&"shell")).is_true()
	assert_bool(pockets.add(&"shell")).is_false()

	assert_bool(pockets.has(&"shell")).is_true()
	assert_array(pockets.ids()).contains_exactly([&"shell"])


func test_it_says_when_something_goes_in_or_out() -> void:
	var pockets: Pockets = Pockets.new()
	var seen: Array[StringName] = []
	var changes: Array[int] = [0]
	pockets.added.connect(func(id: StringName) -> void: seen.append(id))
	pockets.changed.connect(func() -> void: changes[0] += 1)

	pockets.add(&"shell")
	pockets.add(&"shell")
	pockets.remove(&"shell")
	pockets.remove(&"shell")

	assert_array(seen).contains_exactly([&"shell"])
	assert_int(changes[0]).is_equal(2)
	assert_bool(pockets.has(&"shell")).is_false()


func test_a_new_game_empties_the_pockets() -> void:
	var game: GameState = GameState.new()
	auto_free(game)
	game.pockets.add(&"shell")

	game.new_game()

	assert_bool(game.pockets.has(&"shell")).is_false()


func test_pockets_are_saved_and_come_back() -> void:
	var pockets: Pockets = Pockets.new()
	pockets.add(&"shell")

	assert_bool(SaveGame.write(SaveGame.capture(null, 1.0, null, PlayerLook.Body.BOY,
			pockets))).is_true()
	var other: Pockets = Pockets.new()
	other.add(&"stale")
	SaveGame.restore(SaveGame.read(), null, null, null, other)

	assert_bool(other.has(&"shell")).is_true()
	assert_bool(other.has(&"stale")).is_false()


func test_a_save_from_before_pockets_still_loads() -> void:
	var old: Dictionary = SaveGame.capture(null, 1.0)
	old.erase("pockets")
	assert_bool(SaveGame.write(old)).is_true()
	var pockets: Pockets = Pockets.new()

	SaveGame.restore(SaveGame.read(), null, null, null, pockets)

	assert_array(pockets.ids()).is_empty()
