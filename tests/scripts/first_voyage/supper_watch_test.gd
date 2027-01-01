extends GameTestSuite

const Song = preload("res://scripts/intro/supper_song.gd")
const IslandRun = preload("res://scripts/first_voyage/island.gd")
const OakOpening = preload("res://scripts/first_voyage/supper_watch.gd")


func test_leaving_early_returns_control_at_the_oak_without_the_boat_errand() -> void:
	var island: PackedScene = load(OakOpening.HOME) as PackedScene
	assert_object(island).is_not_null()
	var run: OakOpening = auto_free(OakOpening.new())
	var runner: GdUnitSceneRunner = scene_runner(run)
	run.cards.skip()
	var opened: bool = await wait_for_signal(run.telescope_opened, 18.0)
	assert_bool(opened).is_true()
	if not opened:
		return
	var walk: IslandRun = run.voyage
	hold_islanders_still(walk.world)
	walk.book.prefix = "user://supper_watch_%d" % OS.get_process_id()
	assert_bool(run.glass.global_position.is_equal_approx(walk.hut.lookout_eye())).is_true()
	assert_bool(run.watch_state.found).is_false()
	assert_bool(walk.days.pages.written.has(DayPages.SUPPER)).is_false()
	run._lower()
	var talk: Conversation = run.departure.talk
	var started: bool = await wait_for_signal(talk.started, 6.0)
	assert_bool(started).is_true()
	if not started:
		return
	var chose: bool = false
	var called: bool = false
	for step: int in 270:
		if not talk.is_active():
			break
		chose = chose or talk.choices_waiting() > 0
		called = called or talk.shown_speaker() == &"nell"
		talk.press()
		await physics_ticks(runner, 2)
	assert_bool(talk.is_active()).is_false()
	assert_bool(chose).is_true()
	assert_bool(called).is_false()
	await physics_ticks(runner, 65)
	assert_bool(walk.player.controls_enabled).is_true()
	assert_bool(walk.player.camera_rig.camera.is_current()).is_true()
	assert_bool(walk.player.is_on_floor()).is_true()
	assert_bool(walk.days.pages.written.has(DayPages.SUPPER)).is_true()
	var rail: Vector3 = walk.clem.global_position
	assert_bool(walk._load_checkpoint()).is_true()
	await physics_ticks(runner, 5)
	assert_bool(walk.clem.global_position.distance_to(rail) < 0.5).is_true()
	assert_bool(walk.days.pages.written.has(DayPages.SUPPER)).is_true()
	assert_bool(walk.days.pages.written.has(DayPages.OUTING)).is_false()
	assert_bool(walk.outing.active).is_false()
	assert_bool(walk.player.toolbar.has_tool(Grapple.TOOL.id)).is_false()
	var supper: OakOpening.SupperRun = walk as OakOpening.SupperRun
	# A player following the path must not strand Clem at the first long
	# segment when the target is recomputed between two waypoints.
	supper._leg = supper.Leg.WOOD
	supper._rejoin(supper._outbound[0])
	var clearing: Vector3 = supper.wood.centre
	var original_gap: float = clearing.distance_to(supper.clem.global_position)
	walk._place(clearing)
	await physics_ticks(runner, 118)
	assert_float(clearing.distance_to(supper.clem.global_position)).is_less(original_gap * 0.7)
	assert_bool(supper._load_checkpoint()).is_true()
	await physics_ticks(runner, 3)
	# The morning tools and the pot survive a mid-outing reload. Turning to
	# a different spread must leave the unread recipe waiting for us.
	assert_bool(supper.wood.give()).is_true()
	supper.lunch.learned = true
	supper.lunch.simmering = true
	supper.notes.stock_unread = true
	supper._write(DayPages.LUNCH)
	supper._write(DayPages.STICK)
	var health: Hearts = (walk.player.get_node(^"Duellist") as Duellist).hearts
	var kept_health: int = health.halves
	health.hurt()
	supper.lunch.simmering = false
	supper.notes.stock_unread = false
	assert_bool(supper._load_checkpoint()).is_true()
	assert_int(health.halves).is_equal(kept_health)
	assert_bool(supper.wood.given).is_true()
	assert_bool(supper.player.toolbar.has_tool(supper.wood.STICK.id)).is_true()
	assert_bool(supper.lunch.simmering).is_true()
	assert_object(supper.lunch.meal).is_not_null()
	assert_bool(supper.lunch.meal.heating).is_true()
	supper.notes.read_pages(supper.days.pages, supper.days.clock.says())
	assert_bool(supper.notes.stock_unread).is_true()
	supper.notes.turn(-1)
	assert_bool(supper.notes.stock_unread).is_false()
	supper.notes.page.hide()
	# Neither a find nor waiting for the clock is required to ask to go home.
	assert_bool(supper._beside_clem()).is_true()
	assert_bool(walk.player.get_collision_exceptions().has(walk.clem)).is_true()
	supper._use()
	assert_bool(supper.talk.is_active()).is_true()
	for tick: int in 30:
		if supper.talk.choices_waiting() > 0:
			break
		supper.talk.press()
		await physics_ticks(runner, 2)
	assert_int(supper.talk.choices_waiting()).is_greater(1)
	supper.talk.move_choice(1)
	supper.talk.press()
	for tick: int in 30:
		if supper.talk.shown_speaker() == &"nell":
			break
		supper.talk.press()
		await physics_ticks(runner, 3)
	assert_bool(supper.talk.shown_speaker() == &"nell").is_true()
	# Choosing more time is remembered. Talking again offers a route back.
	await _ask_for_time(runner, supper)
	assert_bool(supper._bell).is_true()
	assert_bool(supper._company == supper.Company.LINGER).is_true()
	assert_bool(supper._topic() == &"ready").is_true()
	# After choosing more time, the nearby twin must not hide how to use
	# bait. The lesson changes when the player puts the fish in hand.
	var shore: Vector3 = supper.wreck.guard.global_position.move_toward(supper.lunch.net, 8)
	walk._place(shore)
	supper._rejoin(shore + Vector3.RIGHT)
	assert_bool(walk.player.toolbar.add_tool(NetFishing.TOOL)).is_true()
	assert_bool(walk.player.toolbar.add(ItemInstance.new(NetFishing.HERRING))).is_true()
	var fish_slot: int = -1
	for index: int in Toolbar.SLOT_COUNT:
		if walk.player.toolbar.get_tool(index) == NetFishing.TOOL:
			walk.player.toolbar.select(index)
		var item: ItemInstance = walk.player.toolbar.get_item(index)
		if item != null and item.item == NetFishing.HERRING:
			fish_slot = index
	assert_bool(supper._beside_clem()).is_true()
	supper._process(0.0)
	var choose: String = walk.notes.objective.text
	assert_str(choose).is_not_empty()
	assert_int(fish_slot).is_greater_equal(0)
	walk.player.toolbar.select(fish_slot)
	supper._process(0.0)
	assert_str(walk.notes.objective.text).is_not_equal(choose)
	assert_bool(supper._load_checkpoint()).is_true()
	# Pick up a keepsake, reload during the reach, and bring it home exactly once.
	var before_find: int = Game.pockets.coins
	var shell: Vector3 = supper.finds._models[0].global_position
	walk._place(shell + Vector3.UP * 0.12)
	await physics_ticks(runner, 5)
	assert_int(supper.finds.target(walk.player.global_position)).is_zero()
	supper._use()
	assert_bool(supper.talk.is_active()).is_true()
	var gifts: ChestCues = walk.world.get_node(^"Errand/GiftCues") as ChestCues
	assert_object(gifts.treasure()).is_not_null()
	await _read_gift(runner, supper)
	assert_object(gifts.treasure()).is_null()
	assert_bool(walk._load_checkpoint()).is_true()
	assert_bool(walk.days.pages.written.has(DayPages.FINDS)).is_true()
	var paid: int = Game.pockets.coins
	assert_int(paid).is_greater(before_find)
	supper.finds.take(0)
	assert_int(Game.pockets.coins).is_equal(paid)
	assert_int(supper.finds.target(shell)).is_equal(-1)
	var shelf: Node3D = supper.finds.ledge
	# Coming up with a find should bring the twin back, even mid-walk.
	# A reload during the turn must not send them all the way down first.
	supper._stop = 3
	var mid: int = supper._outbound.size() - 3
	supper._rejoin(supper._outbound[mid])
	supper._travel(supper.Leg.WOOD, supper._outbound.slice(mid + 1))
	walk._place(shelf.to_global(Vector3(0, -0.9, 0.7)))
	await physics_ticks(runner, 5)
	var returning: PackedVector3Array = supper._walker.remaining()
	assert_bool(returning.is_empty()).is_false()
	if not returning.is_empty():
		assert_float(returning[-1].distance_to(shelf.global_position)).is_less(
				supper._outbound[-1].distance_to(shelf.global_position))
	supper._use()
	assert_bool(walk._load_checkpoint()).is_true()
	assert_int(supper.finds.carried).is_zero()
	assert_int(supper.finds.displayed).is_equal(1)
	assert_bool(supper._walker.is_walking).is_true()
	assert_int(Game.pockets.coins).is_equal(paid)
	assert_bool(supper.finds._models[0].visible).is_true()
	assert_float(supper.finds._models[0].global_position.distance_to(
			shelf.global_position)).is_less(1.0)
	# A child slipping off the upstream side of the root must be able to
	# walk out into the pool. Reproduce the pinch against the terrain.
	var trapped: Vector3 = supper.pool.to_global(Vector3(-3.78, 7.32, -2.21))
	walk._place(trapped)
	walk.player.camera_rig.look_along(Vector3.LEFT)
	walk.player.camera_rig.reframe()
	await physics_ticks(runner, 8)
	await self.walk(runner, "move_up", 60)
	assert_float(walk.player.global_position.distance_to(trapped)).is_greater(1.0)
	await _by_the_rope(runner, supper)
	var purse: int = Game.pockets.coins
	walk._place(supper.pool.coins.global_position + Vector3.UP * 0.38)
	await physics_ticks(runner, 69)
	assert_bool(supper.pool.near_coin()).is_true()
	supper._use()
	assert_bool(supper.talk.is_active()).is_true()
	await _read_gift(runner, supper)
	assert_bool(walk._load_checkpoint()).is_true()
	assert_bool(supper.pool.near_coin()).is_false()
	assert_bool(supper.pool.coins.visible).is_false()
	await physics_ticks(runner, 5)
	assert_int(Game.pockets.coins).is_greater(purse)
	assert_bool(supper.pool.near_coin()).is_false()
	# Opening underwater keeps both hands free. A reload owes exactly one reveal.
	walk._place(supper.reef.chest.global_position + Vector3.UP * 0.35 + Vector3.RIGHT)
	walk.world.swimmer.begin_under(Vector3.FORWARD)
	await physics_ticks(runner, 2)
	assert_bool(supper.reef.can_open(walk.world.swimmer)).is_true()
	assert_bool(supper._action().is_empty()).is_false()
	supper._process(0.016)
	assert_bool(supper.notes.prompt.text.contains(supper._action())).is_true()
	supper._use()
	assert_bool(supper.reef.chest.is_opened()).is_true()
	assert_bool(supper.talk.is_active()).is_false()
	assert_bool(walk._load_checkpoint()).is_true()
	await physics_ticks(runner, 38)
	assert_bool(supper.talk.is_active()).is_true()
	assert_bool(supper.reef.chest.is_opened()).is_true()
	assert_bool(walk.days.pages.written.has(DayPages.ARCH)).is_true()
	await _read_gift(runner, supper)
	assert_bool(walk._load_checkpoint()).is_true()
	await physics_ticks(runner, 32)
	assert_bool(supper.talk.is_active()).is_false()
	assert_bool(supper.finds.carried & (1 << supper.Reef.REWARD) != 0).is_true()
	walk._place(shelf.to_global(Vector3(0, -0.9, 0.7)))
	await physics_ticks(runner, 5)
	supper._use()
	assert_bool(walk._load_checkpoint()).is_true()
	assert_bool(supper.finds._pearl.visible).is_true()
	assert_int(supper.finds.carried).is_zero()
	assert_bool(supper.reef.chest.is_opened()).is_true()
	# The last discovery still has a payoff after "a little longer".
	var before_last: int = Game.pockets.coins
	for find: int in supper.finds.TITLES.size():
		supper.finds.take(find)
	assert_int(Game.pockets.coins).is_greater(before_last)
	assert_bool(supper._complete()).is_true()
	assert_bool(supper._topic() == &"full").is_true()
	supper._chat(supper._topic())
	await _read_gift(runner, supper)
	assert_bool(supper._load_checkpoint()).is_true()
	assert_bool(supper._shared_all).is_true()
	assert_bool(supper._company == supper.Company.TOGETHER).is_true()
	assert_bool(supper._topic() == &"ready").is_true()
	# A passing footstep must not overwrite the distraction.
	var guard: OakOpening.SupperRun.Wreck.Guard = supper.wreck.guard
	var aim: Vector3 = guard.global_position + Vector3.RIGHT * 2.0
	guard.distract(aim)
	guard.hear(guard.global_position, 5.0)
	await physics_ticks(runner, 4)
	assert_float(guard.investigate).is_greater(0.0)
	assert_bool(guard._stone.is_equal_approx(aim)).is_true()
	# Breaking the boards clears the opening immediately, including after
	# loading during the fall. A fresh intact wreck must be usable again.
	supper.wreck._break()
	await physics_ticks(runner, 2)
	assert_bool(supper.wreck.broken).is_true()
	assert_int(supper.wreck.bow._body.collision_layer).is_zero()
	supper.wreck.restore(true, false, false)
	await physics_ticks(runner, 2)
	assert_bool(supper.wreck.bow.visible).is_false()
	supper.wreck.restore(false, false, false)
	await physics_ticks(runner, 2)
	assert_bool(supper.wreck.bow.visible).is_true()
	assert_int(supper.wreck.bow._body.collision_layer).is_greater(0)
	var herb: Gatherable3D
	var other: Gatherable3D
	for plant: Gatherable3D in supper.garden.crops:
		if plant.item.id == &"thyme":
			herb = plant
		else:
			other = plant
	assert_object(herb).is_not_null()
	assert_object(other).is_not_null()
	# Changing our mind on the path must keep the route but stop the walker.
	supper._stop = 6
	supper._rejoin(supper._outbound[0])
	supper._wood()
	walk._place(walk.clem.global_position + Vector3.RIGHT)
	await physics_ticks(runner, 5)
	await _ask_for_time(runner, supper)
	var waiting: Vector3 = walk.clem.global_position
	await physics_ticks(runner, 25)
	assert_bool(supper._walker.is_walking).is_true()
	assert_float(waiting.distance_to(walk.clem.global_position)).is_less(0.15)
	# An early arrival can put off the garden even standing at the gate.
	supper._bell = false
	walk._place(herb.global_position + Vector3.UP * 0.15)
	await physics_ticks(runner, 14)
	assert_bool(supper.talk.shown_speaker() == &"nell").is_true()
	await _ask_for_time(runner, supper)
	await physics_ticks(runner, 10)
	assert_bool(supper._leg < supper.Leg.GARDEN).is_true()
	assert_bool(supper._waiting_at_gate).is_true()
	# A shortcut to the garden must work even if Clem is still at the oak.
	walk._place(supper._outbound[0])
	await physics_ticks(runner, 6)
	walk._place(herb.global_position + Vector3.UP * 0.15)
	await physics_ticks(runner, 6)
	assert_bool(supper._leg == supper.Leg.GARDEN).is_true()
	assert_bool(herb.is_pickable()).is_false()
	assert_bool(herb.pick(walk.player)).is_false()
	if supper.talk.is_active():
		assert_bool(supper.talk.shown_speaker() == &"nell").is_true()
		await _read_gift(runner, supper)
		await physics_ticks(runner, 4)
	assert_bool(walk.days.pages.written.has(DayPages.TESS)).is_true()
	walk._place(supper.garden.tess.global_position + Vector3(0.75, 0.3, 0.7))
	await physics_ticks(runner, 8)
	supper._use()
	assert_bool(supper.talk.is_active()).is_true()
	for i: int in 20:
		if not supper.talk.is_active():
			break
		supper.talk.press()
		await physics_ticks(runner, 2)
	assert_bool(herb.is_pickable()).is_true()
	assert_bool(walk.days.pages.written.has(DayPages.THYME)).is_true()
	# The twins can walk around the bean row to the watering can without
	# jumping, even with Tess at her post and Clem waiting by the trellis.
	supper._rejoin(supper.Garden.BEANS)
	walk._place(Vector3(-24.22, 25.39, 56.08))
	walk.player.camera_rig.look_along(Vector3.RIGHT)
	walk.player.camera_rig.reframe()
	await physics_ticks(runner, 16)
	await self.walk(runner, "move_up", 72)
	walk.player.camera_rig.look_along(Vector3.FORWARD)
	walk.player.camera_rig.reframe()
	await self.walk(runner, "move_up", 56)
	assert_bool(supper.garden.nearest(walk.player) == herb).is_true()
	assert_bool(supper._can_talk()).is_false()
	for plant: Gatherable3D in supper.garden.crops:
		if plant != herb:
			assert_bool(plant.is_pickable()).is_false()
			assert_bool(plant.pick(walk.player)).is_false()
	walk._place(other.global_position + Vector3.UP * 0.1)
	await physics_ticks(runner, 8)
	var before: Dictionary = walk.player.toolbar.to_dict()
	supper._use()
	assert_bool(not walk.notes.note.text.is_empty()).is_true()
	assert_dict(walk.player.toolbar.to_dict()).is_equal(before)
	assert_bool(other.is_bare).is_false()
	assert_bool(walk.days.pages.written.has(DayPages.HOMEWARD)).is_false()
	assert_bool(supper._load_checkpoint()).is_true()
	assert_bool(other.is_bare).is_false()
	assert_bool(other.is_pickable()).is_false()
	assert_bool(walk.player.toolbar.has_item(other.item.id)).is_false()
	assert_bool(herb.is_pickable()).is_true()
	walk._place(herb.global_position + Vector3.UP * 0.1)
	await physics_ticks(runner, 8)
	supper._use()
	assert_bool(walk.player.toolbar.has_item(&"thyme")).is_true()
	assert_bool(supper.talk.is_active()).is_true()
	assert_object(gifts.treasure()).is_not_null()
	await _read_gift(runner, supper)
	assert_bool(walk.player.controls_enabled).is_true()
	assert_bool(supper._load_checkpoint()).is_true()
	assert_bool(herb.is_bare).is_true()
	assert_bool(herb.pick(walk.player)).is_false()
	assert_bool(other.pick(walk.player)).is_false()
	assert_bool(walk.player.toolbar.has_item(&"thyme")).is_true()
	assert_bool(walk.days.pages.written.has(DayPages.HOMEWARD)).is_true()
	assert_bool(walk.outing.active).is_false()
	assert_bool(walk.player.toolbar.has_tool(Grapple.TOOL.id)).is_false()
	# The twin shows the exit even when we stay beside the thyme after loading.
	var first_step: Vector3 = walk.clem.global_position
	await physics_ticks(runner, 95)
	assert_bool(supper._leg == OakOpening.SupperRun.Leg.HOME).is_true()
	assert_float(walk.clem.global_position.distance_to(first_step)).is_greater(0.25)
	# Standing on the picking side of the path should never move the player.
	walk._place(herb.global_position + Vector3(0.76, 0.52, 0.82))
	await physics_ticks(runner, 8)
	var at_bush: Vector3 = walk.player.global_position
	await physics_ticks(runner, 260)
	assert_float(walk.player.global_position.distance_to(at_bush)).is_less(0.18)
	walk._place(supper._door + Vector3.UP * 0.1)
	await physics_ticks(runner, 12)
	assert_str(supper._action()).is_not_empty()
	var flags: Dictionary = Game.dialogue.to_dict()
	await _through_door(runner, supper)
	assert_bool(supper.inside).is_true()
	assert_bool(walk.player.toolbar.has_tool(OakOpening.SupperRun.Family.KNIFE.id)).is_true()
	assert_bool(walk.days.pages.written.has(DayPages.KNIFE)).is_true()
	assert_bool(walk.player.toolbar.has_item(&"thyme")).is_true()
	assert_str(supper._action()).is_not_empty()
	supper._use()
	assert_bool(supper.board.is_chopping()).is_true()
	assert_bool(supper.board.cut_with(walk.player, OakOpening.SupperRun.Family.KNIFE)).is_true()
	var progress: Vector2i = supper.board.cut_progress()
	assert_int(progress.x).is_greater(0)
	# Simulate returning at handback. An automatic opening page must not
	# overwrite the cut while the player decides which voyage to play.
	supper.board.stop_chopping()
	supper.inside = false
	supper._offer_resume()
	assert_bool(supper.talk.is_active()).is_true()
	await _read_gift(runner, supper)
	assert_bool(supper.inside).is_true()
	assert_bool(supper.board.cut_progress() == progress).is_true()
	assert_bool(supper._load_checkpoint()).is_true()
	await physics_ticks(runner, 5)
	assert_bool(supper.inside).is_true()
	assert_bool(walk.player.controls_enabled).is_true()
	assert_bool(supper.board.cut_progress() == progress).is_true()
	var entry: Node3D = supper._room.get_node(^"Marks/kitchen_player") as Node3D
	walk._place(entry.global_position)
	await physics_ticks(runner, 4)
	await _through_door(runner, supper)
	assert_bool(supper.inside).is_false()
	await _through_door(runner, supper)
	assert_bool(supper.inside).is_true()
	assert_bool(supper.board.cut_progress() == progress).is_true()
	await _finish_supper(runner, supper)
	assert_dict(Game.dialogue.to_dict()).is_equal(flags)


# Both banks cross dry by the rope with a run at it, a lazy go only gets wet and can be
# waded out of, and Clem answers each bet once.
func _by_the_rope(runner: GdUnitSceneRunner, walk: OakOpening.SupperRun) -> void:
	var was: Array[int] = [walk._stop, walk._leg]
	walk._stop = 2
	walk._leg = walk.Leg.WOOD
	var answers: Array[bool] = []
	walk.pool.landed.connect(func(dry: bool) -> void: answers.append(dry))
	# What a landing writes is saved then and there, so saving has to be allowed by now.
	var refused: Array[String] = []
	walk.pool.landed.connect(func(_dry: bool) -> void: refused.append(walk.why_not()))
	# Only a fall into the spring splashes; feet that skim it at a catch don't.
	var splashes: Array[bool] = []
	walk.pool.splashed.connect(func() -> void: splashes.append(true))
	walk._place(walk.pool.to_global(Vector3(walk.pool.BANK + 1.0, 8.5, 0)))
	walk.player.camera_rig.look_along(walk.pool.global_basis.x * -1.0)
	walk.player.camera_rig.reframe()
	await physics_ticks(runner, 30)
	runner.simulate_action_press("move_up")
	for tick: int in 120:
		if walk.pool.to_local(walk.player.global_position).x < 3.2:
			break
		await physics_ticks(runner, 1)
	runner.simulate_action_press("jump")
	await physics_ticks(runner, 60)
	runner.simulate_action_release("jump")
	runner.simulate_action_release("move_up")
	assert_bool(walk.pool.swing.is_riding()).is_true()
	assert_array(splashes).is_empty()
	walk.pool.let_go_now()
	for side: float in [1.0, -1.0]:
		answers.clear()
		walk._bet = 1
		await _go_by_rope(runner, walk, side, true)
		assert_array(answers).is_equal([true])
		assert_float(walk.pool.to_local(walk.player.global_position).x * side).is_less(0.0)
	assert_bool(walk.days.pages.written.has(DayPages.ROPE)).is_true()
	assert_array(refused).is_equal(["", ""])
	answers.clear()
	splashes.clear()
	await _go_by_rope(runner, walk, 1.0, false)
	assert_array(answers).is_equal([false])
	assert_int(splashes.size()).is_equal(1)
	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 100)
	runner.simulate_action_release("move_up")
	await physics_ticks(runner, 10)
	assert_float(walk.player.global_position.y).is_greater(walk.pool.SPRING + 0.3)
	assert_array(answers).is_equal([false])
	# Nothing is saved up there, and loading puts us back on our feet.
	walk._place(walk.pool.to_global(Vector3(walk.pool.BANK, 8.4, 0)))
	walk.pool.swing.take()
	await physics_ticks(runner, 20)
	assert_str(walk.why_not()).is_not_empty()
	assert_bool(walk._load_checkpoint()).is_true()
	await physics_ticks(runner, 30)
	assert_bool(walk.pool.is_busy()).is_false()
	assert_bool(walk.player.controls_enabled).is_true()
	assert_bool(walk.player.is_on_floor()).is_true()
	walk._stop = was[0]
	walk._leg = was[1] as OakOpening.SupperRun.Leg


# One go from a bank: at the rope, jump at the edge, and leap on the way up. With a run
# there is speed to carry across; without one the swing is short.
func _go_by_rope(runner: GdUnitSceneRunner, walk: OakOpening.SupperRun, side: float,
		run_up: bool) -> void:
	var rope: RopeSwing = walk.pool.swing
	var across: Vector3 = walk.pool.global_basis.x * -side
	# The hut side has room for a longer run.
	var from: float = 7.0 if run_up and side > 0.0 else 4.0
	walk._place(walk.pool.to_global(Vector3(side * from, 8.5, 0)))
	walk.player.camera_rig.look_along(across)
	walk.player.camera_rig.reframe()
	await physics_ticks(runner, 30)
	runner.simulate_action_press("move_up")
	if run_up:
		runner.simulate_action_press("sprint")
	for tick: int in 120:
		if walk.pool.to_local(walk.player.global_position).x * side < (3.3 if run_up else 3.2):
			break
		await physics_ticks(runner, 1)
	runner.simulate_action_press("jump")
	for tick: int in 60:
		if rope.is_riding():
			break
		await physics_ticks(runner, 1)
	runner.simulate_action_release("jump")
	runner.simulate_action_release("move_up")
	runner.simulate_action_release("sprint")
	assert_bool(rope.is_riding()).is_true()
	for tick: int in 150:
		await physics_ticks(runner, 1)
		var past: bool = (walk.player.global_position - walk.pool.global_position).dot(across) > 0.0
		if past and (rope.angle() >= 30.0 or rope.swing_velocity().dot(across) < 1.0):
			break
	runner.simulate_action_press("jump")
	await physics_ticks(runner, 2)
	runner.simulate_action_release("jump")
	for tick: int in 200:
		await physics_ticks(runner, 1)
		if not rope.is_busy() and walk.player.is_on_floor():
			break
	await physics_ticks(runner, 30)


func _finish_supper(runner: GdUnitSceneRunner, walk: OakOpening.SupperRun) -> void:
	var cook: Node3D = walk._room.get_node(^"Marks/kitchen_cook") as Node3D
	walk._place(cook.global_position)
	await physics_ticks(runner, 6)
	walk._use()
	for cut: int in 10:
		if not walk.board.has_food_to_cut():
			break
		assert_bool(walk.board.cut_with(walk.player, OakOpening.SupperRun.Family.KNIFE)).is_true()
		await physics_ticks(runner, 12)
	walk.board.stop_chopping()
	await physics_ticks(runner, 6)
	walk._use()
	assert_bool(walk.talk.is_active()).is_true()
	var gifts: ChestCues = walk.world.get_node(^"Errand/GiftCues") as ChestCues
	assert_object(gifts.treasure()).is_not_null()
	await _read_gift(runner, walk)
	assert_object(gifts.treasure()).is_null()
	assert_bool(walk.player.toolbar.has_item(&"herring_fillet")).is_true()
	var hearth: Vector3 = walk.supper.range_area.global_position
	hearth.y = cook.global_position.y
	walk._place(hearth + Vector3.FORWARD * 0.8)
	await physics_ticks(runner, 6)
	await walk._use()
	assert_bool(walk.player.toolbar.has_item(&"herring_fillet")).is_false()
	assert_bool(walk.player.toolbar.has_item(&"thyme")).is_true()
	assert_bool(walk._load_checkpoint()).is_true()
	await physics_ticks(runner, 6)
	await walk._use()
	assert_bool(walk.player.toolbar.has_item(&"thyme")).is_false()
	assert_bool(walk._load_checkpoint()).is_true()
	for tick: int in 180:
		if walk.supper.range_area.enabled:
			break
		await physics_ticks(runner, 6)
	assert_bool(walk.supper.range_area.enabled).is_true()
	walk._use()
	for tick: int in 450:
		if walk.talk.is_active():
			break
		await physics_ticks(runner, 6)
	assert_bool(walk.talk.is_active()).is_true()
	var reply: bool = false
	var echoed: bool = false
	var bell: bool = false
	for tick: int in 320:
		if not walk.talk.is_active():
			break
		reply = reply or walk.talk.choices_waiting() > 0
		var song: Song = walk.supper._dinner._song
		if song != null and song.shot == &"echo" and not echoed:
			var push: InputEventAction = InputEventAction.new()
			push.pressed = true
			push.action = MusicBox.NOTES[1]
			song._input(push)
			walk.talk.press()
			await physics_ticks(runner, 15)
			assert_int(song.next).is_zero()
			assert_bool(walk.supper.learned_song()).is_false()
			for index: int in Song.NOTES:
				push.action = MusicBox.NOTES[index]
				song._input(push)
			echoed = true
		if walk.talk.section() == &"bell":
			assert_bool(echoed).is_true()
			bell = true
		if walk.talk.is_waiting_for_player():
			walk.talk.press()
		await physics_ticks(runner, 4)
	assert_bool(reply).is_true()
	assert_bool(bell).is_true()
	await physics_ticks(runner, 90)
	assert_bool(walk.player.controls_enabled).is_true()
	assert_bool(walk._load_checkpoint()).is_true()
	assert_bool(walk.supper.served()).is_true()
	assert_bool(walk.days.pages.written.has(DayPages.GRAN)).is_true()
	assert_bool(walk.supper.learned_song()).is_true()
	assert_bool(walk.days.pages.written.has(DayPages.SONG)).is_true()
	assert_bool(walk.outing.active).is_false()
	var night: int = walk.days.clock.day()
	var bed: Node3D = walk._room.get_node(^"Upstairs/Marks/upstairs_player") as Node3D
	walk._place(bed.global_position)
	await physics_ticks(runner, 8)
	assert_bool(walk._by_bed()).is_true()
	await _through_door(runner, walk)
	await physics_ticks(runner, 135)
	assert_bool(walk.morning).is_true()
	assert_bool(walk.player.controls_enabled).is_true()
	assert_bool(walk._load_checkpoint()).is_true()
	assert_bool(walk.morning).is_true()
	assert_int(walk.days.clock.day()).is_equal(night + 1)
	assert_bool(walk.days.clock.is_paused()).is_false()
	assert_bool(walk.days.pages.written.has(DayPages.MORNING)).is_true()
	var door: Node3D = walk._room.get_node(^"KitchenDoorway") as Node3D
	walk._place(door.global_position)
	await physics_ticks(runner, 5)
	await _through_door(runner, walk)
	assert_bool(walk._free_roam()).is_true()
	assert_bool(walk._load_checkpoint()).is_true()
	assert_bool(walk._free_roam()).is_true()
	assert_bool(walk.days.village.is_lent(&"Nell")).is_false()
	assert_bool(walk.player.toolbar.has_tool(Grapple.TOOL.id)).is_false()
	assert_bool(walk.wreck.guard.armed_day).is_true()
	assert_int(walk.finds.displayed).is_equal(1 | (1 << walk.Reef.REWARD))
	assert_bool(walk.reef.chest.is_opened()).is_true()
	assert_bool(walk.pool.pocketed).is_true()


func _through_door(runner: GdUnitSceneRunner, supper: OakOpening.SupperRun) -> void:
	supper._use()
	for tick: int in 220:
		if not supper.talk.is_active():
			break
		supper.talk.press()
		await physics_ticks(runner, 3)
	assert_bool(supper.talk.is_active()).is_false()
	await physics_ticks(runner, 5)


func _ask_for_time(runner: GdUnitSceneRunner, supper: OakOpening.SupperRun) -> void:
	if not supper.talk.is_active():
		supper._chat(supper._topic())
	for tick: int in 30:
		if supper.talk.choices_waiting() > 0:
			break
		supper.talk.press()
		await physics_ticks(runner, 2)
	assert_int(supper.talk.choices_waiting()).is_greater(1)
	supper.talk.move_choice(1)
	supper.talk.press()
	await _read_gift(runner, supper)
	assert_bool(supper._load_checkpoint()).is_true()
	assert_bool(supper._company == supper.Company.LINGER).is_true()


func _read_gift(runner: GdUnitSceneRunner, walk: OakOpening.SupperRun) -> void:
	for tick: int in 60:
		if not walk.talk.is_active():
			break
		if walk.talk.is_waiting_for_player():
			walk.talk.press()
		await physics_ticks(runner, 4)
	assert_bool(walk.talk.is_active()).is_false()
