extends GameTestSuite
## Tests for the HUD's word on the crafts (#743): XP rises from the work, the
## ring shows how far the craft has come, and a level reached gets a ribbon
## that waits for the player to be free, one at a time.

var _runner: GdUnitSceneRunner
var _player: Player3D
var _conversation: Conversation
var _hud: Hud3D
var _feedback: CraftFeedback
var _screen: PauseScreen
var _crafts: Crafts


func before_test() -> void:
	_player = new_player_3d_on_floor()
	_conversation = new_conversation(_player)
	_hud = new_hud_3d(_player)
	_feedback = _hud.find_child("CraftFeedback", true, false) as CraftFeedback
	_screen = _hud.find_child("PauseScreen", true, false) as PauseScreen
	_runner = scene_runner(_player.get_parent())
	await physics_ticks(_runner, 5)
	_crafts = Crafts.new()
	_feedback.setup(_player, _crafts, _screen)


func after_test() -> void:
	get_tree().paused = false
	Game.new_game()


# Pays every source on [param craft]'s home path, which reaches level 2.
func _level_up(craft: StringName) -> void:
	for source: StringName in _crafts.craft(craft).home_path:
		_crafts.grant(craft, source, 1.0, _player.global_position + Vector3.UP)


func test_xp_rises_from_where_the_work_was_done() -> void:
	var source: StringName = _crafts.craft(Crafts.CLEANING).home_path[0]
	var at: Vector3 = _player.global_position + Vector3(1.0, 1.0, 0.0)
	_crafts.grant(Crafts.CLEANING, source, 1.0, at)
	var words: Array[FloatingWords] = []
	for child: Node in _player.get_parent().get_children():
		if child is FloatingWords:
			words.append(child as FloatingWords)
	assert_array(words).has_size(1)
	var label: FloatingWords = words[0]
	assert_str(label.text).contains(_crafts.craft(Crafts.CLEANING).display_name)
	assert_float(label.global_position.distance_to(at)).is_less(0.3)


func test_the_ring_shows_for_a_while_and_goes() -> void:
	_crafts.grant(Crafts.COOKING, _crafts.craft(Crafts.COOKING).home_path[0])
	await physics_ticks(_runner, 2)
	assert_str(String(_feedback.ring_on_show())).is_equal(String(Crafts.COOKING))
	await physics_ticks(_runner, roundi(60.0 * (CraftFeedback.RING_SECONDS
			+ CraftFeedback.FADE_SECONDS)) + 10)
	assert_str(String(_feedback.ring_on_show())).is_empty()


func test_a_level_up_shows_one_ribbon_and_then_it_goes() -> void:
	_level_up(Crafts.COMBAT)
	await physics_ticks(_runner, 2)
	assert_array(_feedback.ribbon_on_show()).is_equal([Crafts.COMBAT, 2])
	await physics_ticks(_runner, roundi(60.0 * (CraftFeedback.RIBBON_SECONDS
			+ CraftFeedback.FADE_SECONDS)) + 10)
	assert_array(_feedback.ribbon_on_show()).is_empty()
	assert_int(_feedback.ribbons_waiting()).is_equal(0)


func test_ribbons_come_one_at_a_time_in_order() -> void:
	_level_up(Crafts.CLEANING)
	_level_up(Crafts.COOKING)
	await physics_ticks(_runner, 2)
	assert_array(_feedback.ribbon_on_show()).is_equal([Crafts.CLEANING, 2])
	assert_int(_feedback.ribbons_waiting()).is_equal(1)
	await physics_ticks(_runner, roundi(60.0 * (CraftFeedback.RIBBON_SECONDS
			+ CraftFeedback.FADE_SECONDS)) + 10)
	assert_array(_feedback.ribbon_on_show()).is_equal([Crafts.COOKING, 2])


func test_a_ribbon_waits_for_a_conversation_to_end() -> void:
	play_cutscene(_conversation, _player, "heron: Hello.")
	_level_up(Crafts.COMBAT)
	await physics_ticks(_runner, 30)
	assert_array(_feedback.ribbon_on_show()).is_empty()
	_conversation.stop()
	await physics_ticks(_runner, 5)
	assert_array(_feedback.ribbon_on_show()).is_equal([Crafts.COMBAT, 2])


func test_a_ribbon_waits_while_the_player_cannot_act_or_the_hud_is_away() -> void:
	_player.controls_enabled = false
	_level_up(Crafts.COMBAT)
	# Far longer than a ribbon lasts: its time doesn't run while it waits.
	await physics_ticks(_runner, roundi(60.0 * CraftFeedback.RIBBON_SECONDS) + 30)
	assert_array(_feedback.ribbon_on_show()).is_empty()
	_player.controls_enabled = true
	_hud.hide()
	await physics_ticks(_runner, 10)
	assert_array(_feedback.ribbon_on_show()).is_empty()
	_hud.show()
	await physics_ticks(_runner, 3)
	assert_array(_feedback.ribbon_on_show()).is_equal([Crafts.COMBAT, 2])


func test_a_ribbon_waits_behind_the_pause_screen() -> void:
	_screen.open(PauseScreen.Page.CRAFTS)
	_level_up(Crafts.CLEANING)
	_screen.close()
	await physics_ticks(_runner, 2)
	assert_array(_feedback.ribbon_on_show()).is_equal([Crafts.CLEANING, 2])


func test_loading_a_voyage_shows_nothing() -> void:
	var earned: Crafts = Crafts.new()
	for source: StringName in earned.craft(Crafts.COMBAT).home_path:
		earned.grant(Crafts.COMBAT, source)
	_crafts.restore(earned.to_dict())
	await physics_ticks(_runner, 3)
	assert_int(_crafts.level(Crafts.COMBAT)).is_equal(2)
	assert_array(_feedback.ribbon_on_show()).is_empty()
	assert_int(_feedback.ribbons_waiting()).is_equal(0)
	assert_str(String(_feedback.ring_on_show())).is_empty()
