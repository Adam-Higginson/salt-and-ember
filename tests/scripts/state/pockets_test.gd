extends GameTestSuite
## Tests for Pockets: the purse and the keepsakes that survive the sea (#300).

var _pockets: Pockets
# Each coins_changed as [coins, change].
var _changes: Array[Array] = []


func test_the_lock_remembers_use_across_saves_without_keeping_the_item() -> void:
	var key: ItemInstance = ItemInstance.new(preload("res://data/items/old_woodland_key.tres"))
	assert_bool(_pockets.unlock_wood(null)).is_false()
	assert_bool(_pockets.unlock_wood(ItemInstance.new(preload("res://data/items/crab.tres")))).is_false()
	assert_bool(_pockets.unlock_wood(key)).is_true()
	assert_bool(_pockets.unlock_wood(key)).is_false()
	var saved: Dictionary = _pockets.to_dict()
	_pockets.reset()
	assert_bool(_pockets.wood_unlocked()).is_false()
	_pockets.restore(saved)
	assert_bool(_pockets.wood_unlocked()).is_true()
	assert_bool(_pockets.has(Pockets.WOODLAND_KEY)).is_false()


func before_test() -> void:
	_pockets = Pockets.new()
	_changes = []
	_pockets.coins_changed.connect(
			func(coins: int, change: int) -> void: _changes.append([coins, change]))


func test_starts_empty() -> void:
	assert_int(_pockets.coins).is_equal(0)
	assert_array(_pockets.keepsakes()).is_empty()


func test_earning_adds_coins_and_says_by_how_much() -> void:
	_pockets.earn(3)
	_pockets.earn(2)

	assert_int(_pockets.coins).is_equal(5)
	assert_array(_changes).is_equal([[3, 3], [5, 2]])


func test_spending_takes_coins_but_never_below_nothing() -> void:
	_pockets.earn(4)

	assert_bool(_pockets.spend(3)).is_true()
	assert_bool(_pockets.spend(2)).is_false()
	assert_int(_pockets.coins).is_equal(1)
	assert_array(_changes).is_equal([[4, 4], [1, -3]])


func test_a_keepsake_is_kept_once() -> void:
	var kept: Array[StringName] = []
	_pockets.kept.connect(func(id: StringName) -> void: kept.append(id))

	_pockets.keep(&"shell")
	_pockets.keep(&"shell")

	assert_bool(_pockets.has(&"shell")).is_true()
	assert_bool(_pockets.has(&"feather")).is_false()
	assert_array(kept).is_equal([&"shell"])


func test_reset_empties_the_pockets() -> void:
	_pockets.earn(7)
	_pockets.keep(&"shell")

	_pockets.reset()

	assert_int(_pockets.coins).is_equal(0)
	assert_bool(_pockets.has(&"shell")).is_false()


func test_the_game_has_pockets_and_a_new_game_empties_them() -> void:
	var game: GameState = GameState.new()
	auto_free(game)
	game.pockets.earn(5)
	game.pockets.keep(&"shell")

	game.new_game()

	assert_int(game.pockets.coins).is_equal(0)
	assert_bool(game.pockets.has(&"shell")).is_false()


# --- The save ------------------------------------------------------------------

func test_pockets_come_back_from_a_saved_voyage() -> void:
	_pockets.earn(7)
	_pockets.keep(&"shell")
	var data: Dictionary = SaveGame.capture(null, 1.0, null, PlayerLook.Body.BOY, _pockets)
	SaveGame.write(data)

	var restored: Pockets = Pockets.new()
	SaveGame.restore(SaveGame.read(), null, null, null, restored)

	assert_int(restored.coins).is_equal(7)
	assert_bool(restored.has(&"shell")).is_true()


func test_a_save_from_before_coins_restores_empty_pockets() -> void:
	var restored: Pockets = Pockets.new()
	restored.earn(9)

	SaveGame.restore({"version": SaveGame.VERSION}, null, null, null, restored)

	assert_int(restored.coins).is_equal(0)


func test_pockets_survive_the_capsize_but_the_toolbar_does_not() -> void:
	# The capsize is a change of scene: the player node (and its toolbar) is
	# freed, while Game (and Game.pockets) stays.
	var game: GameState = GameState.new()
	auto_free(game)
	game.pockets.earn(3)
	game.pockets.keep(&"shell")
	var first: Player3D = new_player_3d_on_floor()
	first.toolbar.add(ItemInstance.new(preload("res://data/items/crab.tres")))

	var second: Player3D = new_player_3d_on_floor()

	assert_bool(first.toolbar.has_item(&"crab")).is_true()
	assert_bool(second.toolbar.has_item(&"crab")).is_false()
	assert_int(game.pockets.coins).is_equal(3)
	assert_bool(game.pockets.has(&"shell")).is_true()
