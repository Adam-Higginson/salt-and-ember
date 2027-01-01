extends GameTestSuite
## Tests for the fading HUD: what brings each part back, and what keeps it.

const HEARTS: HudPresence.Part = HudPresence.Part.HEARTS
const TOOLBAR: HudPresence.Part = HudPresence.Part.TOOLBAR
const COINS: HudPresence.Part = HudPresence.Part.COINS


func after_test() -> void:
	GameSettings.restore_defaults()


func test_what_is_not_needed_fades_and_what_is_stays() -> void:
	var presence: HudPresence = HudPresence.new()
	_run(presence, [HEARTS], false)
	assert_float(presence.strength(HEARTS)).is_equal(1.0)
	assert_float(presence.strength(TOOLBAR)).is_equal(0.0)
	assert_float(presence.strength(COINS)).is_equal(0.0)


func test_a_glance_shows_everything_then_lets_it_go() -> void:
	var presence: HudPresence = HudPresence.new()
	_run(presence, [], false)
	presence.glance()
	presence.step([], false, 0.5)
	for part: HudPresence.Part in HudPresence.Part.values():
		assert_float(presence.strength(part)).is_equal(1.0)
	_run(presence, [], false)
	for part: HudPresence.Part in HudPresence.Part.values():
		assert_float(presence.strength(part)).is_equal(0.0)


func test_waking_one_part_leaves_the_rest() -> void:
	var presence: HudPresence = HudPresence.new()
	_run(presence, [], false)
	presence.wake(COINS)
	presence.step([], false, 0.5)
	assert_float(presence.strength(COINS)).is_equal(1.0)
	assert_float(presence.strength(HEARTS)).is_equal(0.0)


func test_always_on_high_contrast_and_a_new_player_keep_everything() -> void:
	var presence: HudPresence = HudPresence.new()
	_run(presence, [], true)
	assert_float(presence.strength(TOOLBAR)).is_equal(1.0)
	GameSettings.toggle_hud_fades()
	_run(presence, [], false)
	assert_float(presence.strength(TOOLBAR)).is_equal(1.0)
	GameSettings.toggle_hud_fades()
	GameSettings.set_interface(false, true)
	_run(presence, [], false)
	assert_float(presence.strength(TOOLBAR)).is_equal(1.0)


func test_in_play_it_fades_and_the_button_a_wound_and_a_new_slot_bring_it_back() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var hud: Hud3D = new_hud_3d(player)
	var wanted: Array[bool] = []
	hud.objective_wanted.connect(func() -> void: wanted.append(true))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 330)
	assert_float(_seen(hud, "Toolbar")).is_equal(0.0)
	assert_float(_seen(hud, "HeartsBar")).is_equal(0.0)
	var hint: Label = hud.get_node("ShowHint") as Label
	assert_bool(hint.visible).is_true()
	# Another part of the HUD reads whether play goes on from this.
	assert_bool(hud.shows_play_parts()).is_true()

	runner.simulate_action_press("show_hud")
	await physics_ticks(runner, 20)
	runner.simulate_action_release("show_hud")
	assert_float(_seen(hud, "Toolbar")).is_equal(1.0)
	assert_float(_seen(hud, "HeartsBar")).is_equal(1.0)
	assert_bool(hint.visible).is_false()
	assert_array(wanted).is_not_empty()

	await physics_ticks(runner, 330)
	assert_float(_seen(hud, "Toolbar")).is_equal(0.0)
	# It has been used, so nobody needs telling again.
	assert_bool(hint.visible).is_false()
	player.toolbar.select(3)
	await physics_ticks(runner, 20)
	assert_float(_seen(hud, "Toolbar")).is_equal(1.0)
	assert_float(_seen(hud, "HeartsBar")).is_equal(0.0)

	duellist_of(player).hearts.hurt()
	await physics_ticks(runner, 330)
	assert_float(_seen(hud, "HeartsBar")).is_equal(1.0)


func test_pausing_puts_the_toolbar_up_for_a_box_and_the_hint_away() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var hud: Hud3D = new_hud_3d(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 330)
	var hint: Label = hud.get_node("ShowHint") as Label
	assert_bool(hint.visible).is_true()
	get_tree().paused = true
	assert_bool(hint.visible).is_false()
	assert_float(_seen(hud, "Toolbar")).is_equal(1.0)
	get_tree().paused = false


func test_a_crab_after_you_shows_the_hearts_even_after_a_fatal_fall() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var hud: Hud3D = new_hud_3d(player)
	var crab: Crab = new_crab(player, Vector3(0, 0, -12))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var duellist: Duellist = duellist_of(player)
	duellist._hurt_by = &"fall"
	assert_bool(duellist.is_threatened()).is_false()
	crab.cycle.tire()
	assert_bool(duellist.is_threatened()).is_true()
	assert_bool(hud._needs_hearts()).is_true()


func test_a_hungry_crab_counts_by_its_mood_not_its_guard() -> void:
	var crab: HungryCrab = HungryCrab.new()
	auto_free(crab)
	# Made with it, but only put under it once it is in a scene.
	auto_free(crab._dial)
	crab.mood = HungryCrab.Mood.FIGHTING
	assert_bool(crab.is_after_you()).is_true()
	crab.mood = HungryCrab.Mood.CALM
	crab.cycle.tire()
	assert_bool(crab.is_after_you()).is_false()


func _seen(hud: Hud3D, part: String) -> float:
	return (hud.get_node(part) as CanvasItem).self_modulate.a


func _run(presence: HudPresence, needed: Array[HudPresence.Part], stays: bool) -> void:
	for i: int in 120:
		presence.step(needed, stays, 0.05)
