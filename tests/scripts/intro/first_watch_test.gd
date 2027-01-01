extends GameTestSuite
## Exercise the actual island, including the F3 shortcut and both performances.

const Watch = preload("res://scripts/intro/first_watch.gd")
const Hands = preload("res://scripts/intro/helping_hands.gd")

var _saved: Dictionary


func before_test() -> void:
	_saved = Game.dialogue.to_dict()
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.restore(_saved)


func test_both_twins_can_reach_each_favour() -> void:
	var original: PlayerLook.Body = Game.look
	for body: PlayerLook.Body in [PlayerLook.Body.BOY, PlayerLook.Body.GIRL]:
		Game.dialogue.reset()
		Game.set_look(body)
		var world: HomeWaters = _favours_moment()
		var runner: GdUnitSceneRunner = scene_runner(world)
		await physics_ticks(runner, 95)
		var hands: Hands = world.get_node(^"Islanders/HelpingHands") as Hands
		var player: Player3D = world.walk.player
		var detector: InteractionDetector3D = player.get_node(
				^"InteractionDetector") as InteractionDetector3D
		var jobs: Array[int] = [1, 1, 2, 3, 3, 4]
		for index: int in jobs.size():
			var job: int = jobs[index]
			if job != hands._job:
				_choose(Hands.PEOPLE[job], 0)
				var page: BookPage = Watch.island_journal(Game.quests, Game.dialogue).pages[0]
				assert_bool(BookView.fits(page)).is_true()
			var spot: Interactable3D = hands._spots[index]
			var side: Vector3 = Vector3.BACK if job == Hands.Job.FLAGS else Vector3.FORWARD
			if job == Hands.Job.SHUTTERS:
				side = Vector3(0.857, 0, 0.515)
			var at: Vector3 = spot.global_position + side - Vector3.UP * 0.79
			place_player_3d(runner, at)
			player.face_towards(spot.global_position)
			await physics_ticks(runner, 10)
			assert_str(detector.interact_prompt()).is_equal(Hands.PROMPTS[index])
			var event: InputEvent = _interact_event(body, true)
			Input.parse_input_event(event)
			await physics_ticks(runner, 3)
			if job == Hands.Job.SHUTTERS:
				await physics_ticks(runner, 205)
			Input.parse_input_event(_interact_event(body, false))
			await physics_ticks(runner, 3)
			if index in [Hands.Spot.WEST, Hands.Spot.TABLE]:
				continue
			assert_bool(Game.dialogue.is_set(Hands.DONE[job])).is_true()
			world.walk.conversation.stop()
			await physics_ticks(runner, 4)
			assert_bool(player.controls_enabled).is_true()
		world.queue_free()
		await get_tree().process_frame
	Game.set_look(original)


func _interact_event(body: PlayerLook.Body, pressed: bool) -> InputEvent:
	if body == PlayerLook.Body.GIRL:
		var pad: InputEventJoypadButton = InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_X
		pad.pressed = pressed
		return pad
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = pressed
	return key


func test_detours_prompt_once_and_release_the_guides_after_the_map() -> void:
	var opening: FlowBeat = OpeningFlow.default_beats()[0]
	var world: HomeWaters = opening.scene.instantiate() as HomeWaters
	auto_free(world)
	opening.prepare.call(world)
	assert_bool(world.walk.first_watch).is_true()
	assert_str(str(world.walk.view_talk)).is_equal("opening_cinematic")
	world.walk.hold_seconds = 0.0
	world.walk.hand_over_seconds = 0.1
	world.title.settle_seconds = 0.05
	world.title.pullback_seconds = 0.1
	world.title.lettering_fade = 0.05
	world.title.exit_fade_seconds = 0.05
	var runner: GdUnitSceneRunner = scene_runner(world)
	hold_islanders_still(world)
	var fern: Crewmate = world.get_node(^"Islanders/Neighbours/Fern") as Crewmate
	(fern.get_node(^"Routine") as Islander).process_mode = Node.PROCESS_MODE_INHERIT
	var watch: Watch = world.get_node(^"Islanders/FirstWatch") as Watch
	var may: Crewmate = world.get_node(^"Islanders/Neighbours/May") as Crewmate
	var home: Vector3 = may.global_position
	var talk: StringName = may.talk
	world.title.press()
	world.title.choice.choose(PlayerLook.Body.BOY)
	await physics_ticks(runner, 45)
	assert_bool(watch._guides.is_empty()).is_true()
	# Fern is out on a round (#885) when the film ends, and must still hold the lane.
	(fern.get_node(^"Routine") as Islander).set_off()
	await physics_ticks(runner, 5)
	assert_bool((fern.get_node(^"Walker") as GroundWalker).is_walking).is_true()
	world.walk.conversation.stop()
	await physics_ticks(runner, 45)
	assert_bool(watch._guides.is_empty()).is_false()
	assert_bool((fern.get_node(^"Walker") as GroundWalker).is_walking).is_false()
	var route: Path3D = world.get_node(^"NellsWay") as Path3D
	for guide: Watch.Guide in watch._guides:
		var spot: Vector3 = guide.person.global_position
		var near: Vector3 = route.to_global(route.curve.get_closest_point(route.to_local(spot)))
		place_player_3d(runner, near)
		await physics_ticks(runner, 5)
		assert_bool(guide.called).is_false()
		place_player_3d(runner, spot.move_toward(near, 1.8))
		await physics_ticks(runner, 5)
		assert_bool(guide.called).is_true()
		assert_bool(guide.person.head.is_seen()).is_true()
		assert_bool(guide.person.head.is_busy()).is_true()
		assert_bool(world.walk.player.controls_enabled).is_true()
		guide.person.head.hush()
		place_player_3d(runner, near)
		await physics_ticks(runner, 5)
		place_player_3d(runner, spot.move_toward(near, 1.8))
		await physics_ticks(runner, 5)
		assert_bool(guide.person.head.is_busy()).is_false()
		await _try_both_edges(runner, world.walk.player, guide)
	var guards: Array[Watch.Guide] = watch._guides.duplicate()
	Game.dialogue.set_flag(&"home_at_nells")
	await physics_ticks(runner, 5)
	assert_int(watch._guides.size()).is_equal(2)
	Game.dialogue.set_flag(&"home_island_map")
	await physics_ticks(runner, 5)
	assert_bool(watch._guides.is_empty()).is_true()
	for guide: Watch.Guide in guards:
		var start: Vector3 = guide.centre + guide.front * 1.4 + Vector3.UP * 0.3
		place_player_3d(runner, start)
		await physics_ticks(runner, 8)
		var beyond: Vector3 = guide.centre - guide.front * 1.3
		assert_bool(await walk_to_3d(runner, world.walk.player, beyond, 100, 0.6)).is_true()
	assert_str(String(may.talk)).is_equal(String(talk))
	assert_float(may.global_position.distance_to(home)).is_less(0.5)


func _try_both_edges(runner: GdUnitSceneRunner, player: Player3D, guide: Watch.Guide) -> void:
	for side: float in [-1.0, 1.0]:
		var lateral: Vector3 = guide.across * side
		var edge: Vector3 = guide.centre + lateral * 0.85
		place_player_3d(runner, edge + guide.front * 1.8 + Vector3.UP * 0.3)
		await physics_ticks(runner, 24)
		var shift: Vector3 = guide.person.global_position - guide.centre
		assert_float(shift.dot(lateral)).is_greater(0.3)
		var beyond: Vector3 = edge - guide.front * 1.3
		assert_bool(await walk_to_3d(runner, player, beyond, 65, 0.6)).is_false()
		assert_float((player.global_position - guide.centre).dot(guide.front)).is_greater(0.0)
		assert_bool(guide.person.head.is_busy()).is_false()
	place_player_3d(runner, guide.centre + guide.front * 4.5)
	await physics_ticks(runner, 40)
	var resting: Vector3 = guide.person.global_position - guide.centre
	assert_float(absf(resting.dot(guide.across))).is_less(0.1)


func test_a_fresh_game_does_not_give_you_the_lantern_at_the_title() -> void:
	var opening: FlowBeat = OpeningFlow.default_beats()[0]
	var world: HomeWaters = opening.scene.instantiate() as HomeWaters
	auto_free(world)
	opening.prepare.call(world)
	assert_bool(world.walk.first_watch).is_true()
	assert_str(str(world.walk.view_talk)).is_equal("opening_cinematic")
	world.walk.hold_seconds = 0.0
	world.walk.hand_over_seconds = 0.1
	world.title.settle_seconds = 0.05
	world.title.pullback_seconds = 0.1
	world.title.lettering_fade = 0.05
	world.title.exit_fade_seconds = 0.05
	var runner: GdUnitSceneRunner = scene_runner(world)
	world.title.press()
	world.title.choice.choose(PlayerLook.Body.BOY)
	await physics_ticks(runner, 45)
	assert_bool(Game.dialogue.is_set(&"home_first_watch")).is_true()
	assert_bool((world.walk.hud.get_node(^"ObjectiveSlip") as Control).visible).is_false()
	var kit: Crewmate = world.get_node(^"Islanders/Neighbours/Kit") as Crewmate
	var gardener: Crewmate = world.get_node(^"Islanders/Gardener") as Crewmate
	var nell: Crewmate = world.get_node(^"Islanders/Neighbours/Nell") as Crewmate
	# Nobody is put away for the film, so nobody appears when it hands over:
	# they only keep quiet through it. Nell is only seen in her kitchen.
	assert_bool(gardener.is_present()).is_true()
	assert_bool(kit.is_present()).is_true()
	assert_bool(gardener.head.muted).is_true()
	assert_bool(kit.head.muted).is_true()
	assert_bool(nell.is_present()).is_false()
	world.walk.conversation.stop()
	await physics_ticks(runner, 45)
	assert_bool(gardener.is_present()).is_true()
	assert_bool(gardener.head.muted).is_false()
	assert_bool(kit.is_present()).is_true()
	assert_bool(kit.head.muted).is_true()
	assert_bool(nell.is_present()).is_false()
	var spirit: LanternSpirit = world.walk.player.get_node(^"LanternSpirit") as LanternSpirit
	assert_bool(spirit.visible).is_false()
	assert_str(String(Game.quests.current_stage(&"home_errand").id)).is_equal("follow")
	assert_bool(world.walk.player.controls_enabled).is_true()
	var light: EveningLight = world.get_node(^"EveningLight") as EveningLight
	assert_bool(light.is_dusk()).is_true()
	var seat: Sit = world.get_node(^"Finds/SunsetSit") as Sit
	assert_str(seat.prompt()).is_empty()
	seat.use(world.walk.player)
	assert_bool(seat.is_sitting()).is_false()
	var duel: Duellist = duellist_of(world.walk.player)
	assert_bool(duel.strike()).is_false()
	assert_bool(duel.raise_pan()).is_false()
	var note: ObjectiveSlip = world.walk.hud.get_node(^"ObjectiveSlip") as ObjectiveSlip
	assert_bool(note.visible).is_true()
	assert_str(note.note.steps[0].words).contains("Nell")
	var twin: Crewmate = world.walk.film_sibling.crewmate
	var walker: GroundWalker = twin.get_node(^"Walker") as GroundWalker
	await physics_ticks(runner, 400)
	assert_bool(note.visible).is_true()
	assert_bool(walker.is_walking).is_false()
	assert_float(twin.global_position.z).is_greater(world.walk.player.global_position.z)
	Game.dialogue.set_flag(&"home_help_kit")
	await physics_ticks(runner, 2)
	# A favour is not the way on: the slip still says where to go.
	assert_str(note.note.steps[0].words).contains("Nell")
	# Down by the nets, Kit has been there all along: walking away from the
	# bench is what lets him speak again.
	place_player_3d(runner, Vector3(17.5, 10.4, 23.3))
	await physics_ticks(runner, 45)
	assert_bool(kit.is_present()).is_true()
	assert_bool(kit.head.muted).is_false()
	Game.dialogue.restore(Game.dialogue.to_dict())
	await physics_ticks(runner, 5)
	assert_bool(note.visible).is_true()
	# The journal is Nell's gift in her kitchen; nothing else hands it over.
	Game.dialogue.set_flag(&"home_journal")
	await physics_ticks(runner, 3)
	assert_str(note.note.steps[0].words).contains("Nell")
	await press(runner, "journal")
	var view: BookView = BookView.find(world.walk.player)
	assert_bool(view.is_open()).is_true()
	var paused: PauseScreen = PauseScreen.find(world.walk.player)
	assert_bool(paused.can_open()).is_false()
	assert_str(view.reading.left_page().lines[0]).is_not_equal(note.note.steps[0].words)
	assert_bool(view.reading.left_page().handwritten).is_true()
	assert_object(world.walk.player.camera_rig.held_shot()).is_not_null()
	assert_bool(note.visible).is_false()
	assert_bool(Game.dialogue.is_set(RecipeBook.OWNED_FLAG)).is_false()
	await press(runner, "journal")
	assert_bool(view.is_open()).is_false()
	assert_object(world.walk.player.camera_rig.held_shot()).is_null()
	assert_bool(world.walk.player.controls_enabled).is_true()
	await physics_ticks(runner, 40)
	assert_bool(paused.can_open()).is_true()
	assert_bool(Game.home_exploration.save().is_empty()).is_false()
	var original_mouse: Input.MouseMode = Input.mouse_mode
	var toggle: InputEventJoypadButton = InputEventJoypadButton.new()
	toggle.button_index = JOY_BUTTON_BACK
	toggle.pressed = true
	await view_button(true)
	assert_bool(get_tree().paused).is_false()
	await press(runner, "local_map")
	assert_bool(get_tree().paused).is_false()
	Game.dialogue.set_flag(&"home_island_map")
	await get_tree().process_frame
	await view_button(true)
	assert_bool(get_tree().paused).is_true()
	assert_bool(view.is_open()).is_false()
	assert_bool(paused.can_open()).is_false()
	var close: InputEventKey = InputEventKey.new()
	close.physical_keycode = KEY_M
	close.pressed = true
	world.get_viewport().push_input(close)
	assert_bool(get_tree().paused).is_false()
	assert_int(Input.mouse_mode).is_equal(original_mouse)
	await get_tree().process_frame
	world.get_viewport().push_input(close)
	assert_bool(get_tree().paused).is_true()
	var read: InputEventJoypadButton = InputEventJoypadButton.new()
	read.button_index = JOY_BUTTON_Y
	read.pressed = true
	world.get_viewport().push_input(read)
	assert_bool(view.is_open()).is_true()
	assert_bool(get_tree().paused).is_false()
	view.close()


func test_reading_the_recipes_leaves_an_unread_story_page_unread() -> void:
	var world: HomeWaters = _favours_moment()
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 95)
	Game.dialogue.set_flag(&"home_journal")
	Game.dialogue.set_flag(&"home_supper_served")
	Watch.Notes.record(Game.dialogue, Watch.Notes.NIGHT)
	assert_bool(Watch.Notes.has_unread_story(Game.dialogue)).is_true()
	runner.simulate_key_pressed(KEY_R)
	await physics_ticks(runner, 2)
	var view: BookView = BookView.find(world.walk.player)
	assert_bool(view.is_open()).is_true()
	assert_bool(view.reading.in_recipes()).is_true()
	assert_bool(Watch.Notes.has_unread_story(Game.dialogue)).is_true()
	view.close()


func test_journal_remembers_unread_spreads_until_each_is_opened() -> void:
	var world: HomeWaters = _favours_moment()
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 95)
	var badge: Control = world.walk.hud.get_node(^"JournalUnread") as Control
	Game.dialogue.set_flag(&"home_journal")
	Game.dialogue.set_flag(Watch.Notes.UNREAD[Watch.Notes.PASSAGE])
	Watch.Notes.record(Game.dialogue, Watch.Notes.STARBACK)
	await physics_ticks(runner, 3)
	assert_bool(badge.visible).is_true()
	await press(runner, "journal")
	var view: BookView = BookView.find(world.walk.player)
	assert_bool(view.is_open()).is_true()
	assert_bool(Watch.Notes.has_unread(Game.dialogue)).is_true()
	assert_bool(view.turn_forward()).is_true()
	assert_bool(Watch.Notes.has_unread(Game.dialogue)).is_false()
	view.close()
	await physics_ticks(runner, 40)
	assert_bool(badge.visible).is_false()
	Game.dialogue.restore(Game.dialogue.to_dict())
	await physics_ticks(runner, 3)
	assert_bool(badge.visible).is_false()


func test_view_is_the_journal_tapped_and_the_map_held() -> void:
	var world: HomeWaters = _favours_moment()
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 95)
	var view: BookView = BookView.find(world.walk.player)
	# With the map and no journal yet, a tap shows the map.
	Game.dialogue.clear(&"home_journal")
	Game.dialogue.set_flag(&"home_island_map")
	await view_button()
	assert_bool(get_tree().paused).is_true()
	await view_button(true)
	assert_bool(get_tree().paused).is_true()
	await view_button()
	assert_bool(get_tree().paused).is_false()
	await physics_ticks(runner, 40)

	Game.dialogue.set_flag(&"home_journal")
	await view_button()
	assert_bool(view.is_open()).is_true()
	await view_button()
	assert_bool(view.is_open()).is_false()
	await physics_ticks(runner, 40)
	# Holding never shows the journal on the way.
	var opened: Array[Book] = []
	var count: Callable = func(book: Book) -> void: opened.append(book)
	view.opened.connect(count)
	await view_button(true)
	assert_array(opened).is_empty()
	view.opened.disconnect(count)
	assert_bool(get_tree().paused).is_true()
	assert_bool(view.is_open()).is_false()
	await view_button()
	assert_bool(get_tree().paused).is_false()
	await physics_ticks(runner, 40)
	# Held from inside the journal, it goes on to the map.
	await view_button()
	assert_bool(view.is_open()).is_true()
	await view_button(true)
	await physics_ticks(runner, 40)
	assert_bool(view.is_open()).is_false()
	assert_bool(get_tree().paused).is_true()
	await view_button()
	assert_bool(get_tree().paused).is_false()


func test_the_recipes_are_pointed_out_until_you_have_been_to_them() -> void:
	var world: HomeWaters = _favours_moment()
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 95)
	var how: Label = world.walk.hud.get_node(^"RecipeHow") as Label
	Game.dialogue.set_flag(&"home_journal")
	# One lesson at a time: the others have been learnt, so none is in the way.
	for learnt: StringName in [&"home_learnt_map", &"home_learnt_hand", &"home_learnt_run"]:
		Game.dialogue.set_flag(learnt)
	# Nor the first walking and looking.
	for hints: Node in get_tree().get_nodes_in_group(ControlHints.GROUP):
		hints.remove_from_group(ControlHints.GROUP)
	for recipe: Recipe in JournalNews.Recipes.drawn():
		Game.dialogue.set_flag(recipe.learned_by)
	await physics_ticks(runner, 3)
	assert_bool(how.visible).is_true()
	await press(runner, "journal")
	var view: BookView = BookView.find(world.walk.player)
	view.show_recipes()
	view.close()
	await physics_ticks(runner, 40)
	# Kept in the save, so it doesn't come back with another new recipe.
	var saved: Dictionary = Game.dialogue.to_dict()
	Game.dialogue.reset()
	Game.dialogue.restore(saved)
	assert_bool(Game.dialogue.is_set(JournalNews.LEARNT)).is_true()
	for recipe: Recipe in JournalNews.Recipes.drawn():
		Game.dialogue.set_flag(recipe.unread_flag)
	await physics_ticks(runner, 3)
	assert_bool(how.visible).is_false()


func test_a_new_recipe_flashes_its_own_badge_until_it_is_read() -> void:
	var world: HomeWaters = _favours_moment()
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 95)
	var book: UnreadBadge = world.walk.hud.get_node(^"JournalUnread") as UnreadBadge
	var pot: UnreadBadge = world.walk.hud.get_node(^"RecipeUnread") as UnreadBadge
	Game.dialogue.set_flag(&"home_journal")
	for flag: StringName in Watch.Notes.UNREAD.values():
		Game.dialogue.clear(flag)
	await physics_ticks(runner, 3)
	assert_bool(pot.visible).is_false()

	for recipe: Recipe in JournalNews.Recipes.drawn():
		Game.dialogue.set_flag(recipe.learned_by)
	for flag: StringName in Watch.Notes.UNREAD.values():
		Game.dialogue.clear(flag)
	await physics_ticks(runner, 3)
	assert_bool(pot.visible).is_true()
	assert_bool(pot.is_flashing()).is_true()
	assert_bool(book.visible).is_false()

	await press(runner, "journal")
	var view: BookView = BookView.find(world.walk.player)
	while view.turn_forward():
		pass
	view.close()
	await physics_ticks(runner, 40)
	assert_bool(pot.visible).is_false()


func test_a_save_made_on_three_sails_keeps_its_journal() -> void:
	Game.dialogue.restore({&"home_first_watch": 1, &"quest.home_errand.started": 1})
	assert_bool(Watch._has_journal()).is_false()
	Game.dialogue.restore({&"home_first_watch": 1, &"quest.home_errand.started": 1,
			&"quest.home_sail.started": 1})
	assert_bool(Watch._has_journal()).is_true()


func test_journal_can_reverse_a_turn_and_close_with_either_twin() -> void:
	var original: PlayerLook.Body = Game.look
	for body: PlayerLook.Body in [PlayerLook.Body.BOY, PlayerLook.Body.GIRL]:
		Game.set_look(body)
		var world: HomeWaters = _favours_moment()
		var runner: GdUnitSceneRunner = scene_runner(world)
		await physics_ticks(runner, 95)
		var player: Player3D = world.walk.player
		var view: BookView = BookView.find(player)
		Game.dialogue.set_flag(&"home_journal")
		# Open at the first spread, with a second to turn to.
		Game.dialogue.set_flag(Watch.Notes.UNREAD[Watch.Notes.PASSAGE])
		Watch.Notes.record(Game.dialogue, Watch.Notes.STARBACK)
		await physics_ticks(runner, 3)
		await press(runner, "journal")
		assert_bool(view.is_open()).is_true()
		assert_object(player.camera_rig.held_shot()).is_not_null()
		assert_bool(view.turn_forward()).is_true()
		await physics_ticks(runner, 6)
		assert_bool(view.turn_back()).is_true()
		assert_int(view.reading.left_index).is_equal(0)
		view.close()
		await physics_ticks(runner, 3)
		assert_object(player.camera_rig.held_shot()).is_null()
		assert_bool(player.controls_enabled).is_true()
		await press(runner, "journal")
		await physics_ticks(runner, 42)
		assert_bool(view.is_open()).is_true()
		assert_bool(view.visible).is_true()
		assert_bool(player.controls_enabled).is_false()
		assert_object(player.camera_rig.held_shot()).is_not_null()
		view.close()
		await physics_ticks(runner, 52)
		assert_bool(view.visible).is_false()
		assert_object(player.camera_rig.held_shot()).is_null()
		assert_bool(player.controls_enabled).is_true()
		assert_bool(PauseScreen.find(player).can_open()).is_true()
		world.queue_free()
		await get_tree().process_frame
	Game.set_look(original)


func test_bench_holds_until_a_separate_stand_press() -> void:
	for body: PlayerLook.Body in [PlayerLook.Body.BOY, PlayerLook.Body.GIRL]:
		Game.dialogue.reset()
		var opening: FlowBeat = OpeningFlow.default_beats()[0]
		var world: HomeWaters = opening.scene.instantiate() as HomeWaters
		auto_free(world)
		opening.prepare.call(world)
		var runner: GdUnitSceneRunner = scene_runner(world)
		world.title.settle_seconds = 0.05
		world.title.pullback_seconds = 0.1
		world.title.lettering_fade = 0.05
		world.title.exit_fade_seconds = 0.05
		world.title.press()
		world.title.choice.choose(body)
		await physics_ticks(runner, 45)
		# Nell gives you your grandad's knife at supper: you haven't got it yet.
		assert_bool(world.walk.player.toolbar.has_tool(&"chefs_knife")).is_false()
		var talk: Conversation = world.walk.conversation
		# Start at the last shot, retaining the selected sibling and real HUD.
		talk.stop()
		var twin: Crewmate = world.get_node(^"Islanders/Twin") as Crewmate
		twin.set_present(true)
		twin.global_transform = world.walk.film_seat.global_transform
		assert_bool(talk.play(HomeWalk.OPENING_FILM, world.walk.player, &"time_to_go")).is_true()
		for tick: int in 300:
			if talk.section() == &"seat":
				break
			if talk.is_showing_words():
				talk.press()
			await physics_ticks(runner, 4)
		assert_str(String(talk.section())).is_equal("seat")
		# Clem says "follow me" before the choice to stand.
		for tick: int in 40:
			if talk.shown_text().contains("Stand up"):
				break
			if talk.is_showing_words():
				talk.press()
			await physics_ticks(runner, 4)
		assert_str(talk.shown_text()).contains("Stand up")
		await physics_ticks(runner, 80)
		assert_bool(world.walk.player.controls_enabled).is_false()
		assert_bool(Game.quests.is_started(&"home_errand")).is_false()
		talk.press()
		assert_str(String(talk.section())).is_equal("gameplay")
		await physics_ticks(runner, 310)
		assert_bool(talk.is_active()).is_false()
		assert_bool(world.walk.player.controls_enabled).is_true()
		assert_str(String(Game.quests.current_stage(&"home_errand").id)).is_equal("follow")
		assert_bool((world.get_node(^"EveningLight") as EveningLight).is_dusk()).is_true()
		assert_float(twin.global_position.x).is_less(world.walk.player.global_position.x)
		world.queue_free()
		await get_tree().process_frame


func test_journal_follows_discoveries_and_restores_the_missing_chain() -> void:
	Game.dialogue.set_flag(&"home_first_watch")
	Game.quests.start(&"home_errand")
	assert_str(String(Watch.next_quest(Game.quests).id)).is_equal("home_errand")
	_choose(&"twin", 0)
	assert_bool(Game.dialogue.is_set(&"home_asked")).is_false()
	Game.dialogue.set_flag(&"find_hideout_spyglass")
	_choose(&"twin", 0)
	assert_bool(Game.dialogue.is_set(&"home_asked")).is_false()
	# Nell's letter used to set this, and the twin waits for it before asking
	# for supper; nothing sets it now (#761). The same goes for the report that
	# the households were helped, which the landing waits for.
	Game.dialogue.set_flag(&"home_notice")
	Game.dialogue.set_flag(&"home_reported")
	var supper: String = Game.quests.find(&"home_errand").title
	assert_str(Watch.island_journal(Game.quests, Game.dialogue).pages[0].heading).is_equal(supper)
	Game.dialogue.set_flag(&"home_at_nells")
	_choose(&"twin", 0)
	assert_bool(Game.dialogue.is_set(&"home_asked")).is_true()
	Game.quests.quietly(func() -> void: _choose(&"fisherman", 0))
	Game.dialogue.set_flag(&"home_herbs")
	var saved: Dictionary = Game.dialogue.to_dict()
	assert_str(String(Watch.next_quest(Game.quests).id)).is_equal("home_chain_round")
	Game.dialogue.set_flag(&"home_chain")
	Game.dialogue.set_flag(&"home_bells")
	Game.dialogue.set_flag(&"home_stew")
	assert_str(String(Watch.next_quest(Game.quests).id)).is_equal("home_landing")
	Game.dialogue.restore(saved)
	assert_str(String(Watch.next_quest(Game.quests).id)).is_equal("home_chain_round")


func test_every_island_entry_fits_in_handwriting_and_has_a_short_hud_reminder() -> void:
	for quest: Quest in Game.quests.all():
		if not String(quest.id).begins_with("home_"):
			continue
		var notes: Book = Book.new()
		Watch._write(notes, quest.title, quest.journal)
		for stage: QuestStage in quest.stages:
			assert_bool(stage.objective.is_empty()).is_false()
			Watch._write(notes, quest.title, stage.journal)
		assert_int(notes.pages.size()).is_equal(quest.stages.size() + 1)
		for page: BookPage in notes.pages:
			assert_bool(page.handwritten).is_true()
			assert_bool(BookView.fits(page)).override_failure_message(
					"%s overflows: %s" % [page.heading, page.lines]).is_true()


func test_boat_reminder_counts_down_until_nell_can_call_everyone_in() -> void:
	Game.dialogue.set_flag(&"home_notice")
	assert_str(_boat_reminder()).contains("two households")
	Game.dialogue.set_flag(&"home_helped")
	assert_str(_boat_reminder()).contains("one more family")
	Game.dialogue.set_flag(&"home_welcome")
	assert_str(_boat_reminder()).contains("village is ready")


func test_the_home_tune_wakes_a_friend_then_the_bells_release_the_boat() -> void:
	var world: HomeWaters = _moment(&"watch_box")
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 90)
	var walk: HomeWalk = world.walk
	var spirit: LanternSpirit = walk.player.get_node(^"LanternSpirit") as LanternSpirit
	var box: MusicBox = world.get_node(^"Islanders/MusicBox") as MusicBox
	assert_bool(spirit.visible or walk.is_ready()).is_false()
	assert_bool(walk.player.toolbar.has_tool(&"chefs_knife")).is_false()
	assert_bool(walk.player.toolbar.has_item(&"frying_pan")).is_false()
	assert_bool(Game.quests.is_active(&"home_music_box")).is_true()
	assert_bool(box.open_free_play()).is_false()
	_choose(&"twin", 0)
	await physics_ticks(runner, 4)
	assert_bool(box.is_playing()).is_true()
	box.cancel()
	assert_bool(spirit.visible).is_false()
	_choose(&"twin", 0)
	await physics_ticks(runner, 4)
	_play(box)
	assert_bool(spirit.visible and spirit.is_humming()).is_true()
	assert_bool(walk.conversation.is_active()).is_true()
	assert_bool(walk.is_ready()).is_false()
	assert_object(spirit.held).is_not_null()
	await physics_ticks(runner, 70)
	var hands: Vector3 = LanternSpirit.follow_spot(walk.player.global_position,
			walk.player.facing, Vector3(0.13, 1.04, -0.52))
	assert_float(spirit.goal_spot().distance_to(hands)).is_less(0.1)
	walk.conversation.stop()
	await physics_ticks(runner, 55)
	assert_object(spirit.held).is_null()
	assert_bool(Game.quests.is_active(&"home_song_of_chain")).is_true()
	var shortcut: InputEventKey = InputEventKey.new()
	shortcut.physical_keycode = KEY_P
	shortcut.pressed = true
	var watch: Node = world.get_node(^"Islanders/FirstWatch")
	watch.call(&"_unhandled_input", shortcut)
	assert_bool(box.is_playing()).is_true()
	var replies: Array[int] = []
	box.home_tune_played.connect(func() -> void: replies.append(1))
	box.perform_note(4)
	box.perform_note(3)
	_play(box)
	assert_int(replies.size()).is_equal(1)
	assert_bool(walk.is_ready()).is_false()
	box.cancel()
	_choose(&"bell_ringer", 0)
	await physics_ticks(runner, 4)
	_play(box)
	assert_bool(Game.dialogue.is_set(&"home_bell_song")).is_true()
	assert_bool(walk.is_ready()).is_true()
	walk.conversation.stop()


func test_returning_the_toy_after_the_music_box_pays_once_and_keeps_the_hint() -> void:
	var purse: Dictionary = Game.pockets.to_dict()
	for moment: StringName in [&"watch_flute", &"watch_reply"]:
		var world: HomeWaters = _moment(moment)
		var runner: GdUnitSceneRunner = scene_runner(world)
		await physics_ticks(runner, 90)
		var player: Player3D = world.walk.player
		var toy: Haul = world.get_node(^"SideJobs/ToyBoat") as Haul
		assert_bool(toy.pick_up(player)).is_true()
		var before: int = Game.pockets.coins
		var hint: String = "bell tower" if moment == &"watch_flute" else "wave"
		for visit: int in 2:
			var talk: Conversation = world.walk.conversation
			assert_bool(talk.begin(&"twin", player)).is_true()
			var words: String = ""
			for step: int in 20:
				if not talk.is_active():
					break
				words += talk.shown_text()
				talk.press()
				await physics_ticks(runner, 2)
			assert_bool(talk.is_active()).is_false()
			assert_bool(words.contains("Two Tideglass")).is_equal(visit == 0)
			assert_str(words).contains(hint)
			assert_int(Game.pockets.coins).is_equal(before + 2)
			assert_int(Game.dialogue.value(&"job_boat")).is_equal(SideJob.State.PAID)
			assert_bool(player.toolbar.has_item(&"toy_boat")).is_false()
		world.queue_free()
		await get_tree().process_frame
		Game.pockets.restore(purse)


func test_watch_shortcuts_are_in_the_book_and_have_a_way_forward() -> void:
	var goals: Dictionary[StringName, StringName] = {
		&"watch_nets": &"home_nets", &"watch_box": &"home_music_box",
		&"watch_flute": &"home_song_of_chain", &"watch_reply": &"home_last_light",
	}
	for id: StringName in goals:
		var state: DialogueState = DialogueState.new()
		var book: QuestBook = QuestBook.load_default(state)
		book.tree = null
		var preset: BeatPreset = BeatLibrary.find(id)
		assert_array(preset.problems(StoryRegistry.load_default())).is_empty()
		var stub: Node = auto_free(Node.new())
		BeatStarter.prepare(preset, stub, state, book)
		assert_bool(book.is_active(goals[id])).override_failure_message(id).is_true()
		assert_object(Watch.next_quest(book)).is_same(book.find(goals[id]))
		var journal: Book = Watch.island_journal(book, state)
		assert_str(journal.pages[0].heading).is_equal(book.find(goals[id]).title)
		for page: BookPage in journal.pages:
			assert_bool(BookView.fits(page)).override_failure_message(page.heading).is_true()


func test_a_new_games_boat_reminder_never_sends_you_to_the_jetty() -> void:
	# Nell is only at her cottage now (#761): the jetty errand is cut.
	Game.dialogue.set_flag(&"home_first_watch")
	assert_str(_boat_reminder()).not_contains("jetty")
	Game.dialogue.set_flag(&"find_hideout_spyglass")
	assert_str(_boat_reminder()).not_contains("jetty")


func _boat_reminder() -> String:
	var talk: DialogueRunner = DialogueRunner.new()
	assert_bool(talk.start(DialogueLibrary.find(&"home_before_light"), Game.dialogue)).is_true()
	return talk.line.text


## The island once the neighbours have been asked for help. Nothing sets
## home_notice any more (Nell's jetty conversation is cut, #761), so the moment
## is built here: the favours still read it.
func _favours_moment() -> HomeWaters:
	var preset: BeatPreset = BeatPreset.new()
	preset.title = "Favours"
	preset.scene = "res://scenes/prototype/intro/home_waters.tscn"
	preset.home_entry = BeatPreset.HomeEntry.ASHORE
	preset.flags = {&"home_first_watch": 1, &"find_hideout_spyglass": 1,
			&"home_notice": 1, &"quest.home_errand.started": 1}
	var world: HomeWaters = (load(preset.scene) as PackedScene).instantiate() as HomeWaters
	auto_free(world)
	BeatStarter.prepare(preset, world, Game.dialogue, Game.quests)
	world.walk.hand_over_seconds = 0.1
	return world


func test_the_view_follows_a_twin_ahead_and_never_swings_back_to_one_behind() -> void:
	var twin: Vector3 = Vector3(0, 0, -5)
	var next: Vector3 = Vector3(0, 0, -9)
	assert_bool(Watch.follows(Vector3.ZERO, twin, next)).is_true()
	assert_bool(Watch.follows(Vector3(0, 0, -8), twin, next)).is_false()
	assert_bool(Watch.follows(Vector3(0, 0, 40), twin, next)).is_false()


func _moment(id: StringName) -> HomeWaters:
	var preset: BeatPreset = BeatLibrary.find(id)
	var world: HomeWaters = (load(preset.scene) as PackedScene).instantiate() as HomeWaters
	auto_free(world)
	BeatStarter.prepare(preset, world, Game.dialogue, Game.quests)
	world.walk.hand_over_seconds = 0.1
	return world


func _play(box: MusicBox) -> void:
	for i: int in 3:
		box.perform_note(i)


func _choose(who: StringName, choice: int) -> void:
	var talk: DialogueRunner = DialogueRunner.new()
	assert_bool(talk.start(DialogueLibrary.find(who), Game.dialogue)).is_true()
	for i: int in 24:
		if not talk.is_active():
			break
		if talk.is_choosing():
			talk.choose(choice)
		else:
			talk.advance()
	assert_bool(talk.is_active()).is_false()
