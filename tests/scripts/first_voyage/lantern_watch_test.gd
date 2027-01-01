extends GameTestSuite
const Film = preload("res://scripts/first_voyage/lantern_watch.gd")
const Bag = preload("res://scripts/first_voyage/home_shelf/belongings.gd")


func before_test() -> void:
	# A second island in this process must start with its own uncollected finds.
	Game.dialogue.reset()
	Game.pockets.reset()


func after_test() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()


func test_missed_splash_returning_and_fitting_early_salvage() -> void:
	var island := load(Film.HOME) as PackedScene
	assert_object(island).is_not_null()
	var film: Film = auto_free(Film.new())
	var runner: GdUnitSceneRunner = scene_runner(film)
	film.cards.skip()
	var opened: bool = await wait_for_signal(film.telescope_opened, 20.0)
	assert_bool(opened).is_true()
	if not opened:
		return
	var run := film.voyage as Film.Morning
	hold_islanders_still(run.world)
	run.book.prefix = "user://shoal_test_%d" % OS.get_process_id()
	film._lower()
	if not await wait_for_signal(film.departure.talk.started, 7.0):
		fail("The twins never left the glass")
		return
	await _finish(runner, film.departure.talk)
	await physics_ticks(runner, 61)
	assert_bool(run._ready_to_play).is_true()
	_check_dive(run)
	assert_bool(run.player.toolbar.has_tool(Grapple.TOOL.id)).is_false()
	assert_bool(run.days.pages.written.has(DayPages.CHART)).is_true()
	assert_bool(run.days.pages.written.has(DayPages.TIDEGLASS)).is_false()
	var den := run.room.get_parent() as Film.Morning.Hut.Den
	for tread: Vector3 in den.nest.stair_line:
		assert_bool(run._within_den(den.to_global(tread))).is_true()
		assert_bool(run._within_den(den.to_global(tread + Vector3.UP))).is_true()
	run._place(run._outbound[2])
	await physics_ticks(runner, 6)
	assert_int(run.stage).is_equal(run.Stage.CHART)
	assert_bool(run.talk.is_active()).is_false()
	assert_bool(run.hung).is_false()
	assert_float(run.player.global_position.distance_to(run._outbound[2])).is_greater(0.5)
	run._save()
	assert_bool(run._load_checkpoint()).is_true()
	run._sound_horn()
	assert_int(run.stage).is_equal(run.Stage.CHART)
	run._place(run.room.to_global(Vector3(0, 0.08, 1.44)))
	await physics_ticks(runner, 6)
	run._use()
	assert_bool(run.talk.is_active()).is_true()
	await _finish(runner, run.talk)
	assert_bool(run.hung).is_true()
	assert_int(run.stage).is_equal(run.Stage.HORN)
	assert_bool(run._close.current).is_false()
	run._watch()
	var back := InputEventAction.new()
	back.action = &"menu_back"
	back.pressed = true
	run._input(back)
	assert_bool(run.viewing).is_false()
	assert_bool(run._load_checkpoint()).is_true()
	assert_int(run.stage).is_equal(run.Stage.HORN)
	run._watch()
	var lamp := run.shoal.lantern
	var launch := Vector2(lamp.global_position.x, lamp.global_position.z)
	var shelters := run.world.sea.calm.duplicate()
	assert_float(run.world.sea.calm_at(launch)).is_zero()
	assert_bool(lamp.freeze).is_false()
	await physics_ticks(runner, 50)
	assert_bool(run.days.pages.written.has(DayPages.ROCKS)).is_false()
	for tick: int in 72:
		if lamp.landed and lamp.freeze:
			break
		await physics_ticks(runner, 10)
	assert_int(run.stage).is_equal(run.Stage.SIGHTED)
	assert_bool(lamp.touched).is_true()
	assert_bool(lamp.landed).is_true()
	assert_bool(lamp.freeze).is_true()
	var beached := lamp.global_position
	assert_bool(run.days.pages.written.has(DayPages.ROCKS)).is_true()
	run._input(back)
	await _finish(runner, run.talk)
	assert_int(run.stage).is_equal(run.Stage.BEACH)
	assert_bool(run._load_checkpoint()).is_true()
	assert_float(run.world.sea.calm_at(launch)).is_greater(0.0)
	for pool: Vector4 in shelters:
		assert_bool(run.world.sea.calm.has(pool)).is_true()
	var settled := run.world.sea.calm.duplicate()
	run.shoal.settle(true)
	assert_bool(run.world.sea.calm == settled).is_true()
	assert_bool(lamp.visible).is_true()
	assert_bool(lamp.freeze).is_true()
	assert_float(lamp.global_position.distance_to(beached)).is_less(0.35)
	# A real early repair. The player can solve the bees before seeing the boat.
	run._place(run.lunch.pot + Vector3.LEFT)
	await physics_ticks(runner, 6)
	run._use()
	assert_bool(run.apiary.lit).is_false()
	assert_str(run.lunch.action()).is_empty()
	run.tinderbox = true
	run._use()
	assert_bool(run.apiary.lit).is_true()
	run._place(run.apiary.patch)
	await physics_ticks(runner, 6)
	run._use()
	await physics_ticks(runner, 10)
	await _finish(runner, run.talk)
	run._place(run.lunch.pot + Vector3.LEFT)
	await physics_ticks(runner, 6)
	run._use()
	assert_bool(run.apiary.smoke.is_lit()).is_true()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.apiary.smoke.is_lit()).is_true()
	run._place(run.apiary.global_position + Vector3.BACK * 1.5)
	await physics_ticks(runner, 18)
	assert_bool(run.days.pages.written.has(DayPages.SMOKE)).is_true()
	run._use()
	await physics_ticks(runner, 12)
	assert_bool(run.talk.is_active()).is_true()
	await _finish(runner, run.talk)
	assert_bool(run.apiary.swarm.guards).is_false()
	run._place(run.apiary.to_global(Vector3(1.0, 0.2, -1.47)))
	await physics_ticks(runner, 24)
	run._use()
	for tick: int in 60:
		if run.talk.is_active():
			break
		await physics_ticks(runner, 1)
	assert_bool(run.talk.is_active()).is_true()
	await _finish(runner, run.talk)
	assert_bool(run.player.toolbar.has_item(run.HONEY.id)).is_true()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.apiary.swarm.guards).is_false()
	assert_bool(run.player.toolbar.has_item(run.HONEY.id)).is_true()
	assert_bool(run.home.finds.is_there(run.home.finds.source("meadow_honey"))).is_false()
	run._place(DayRowing.WEST_PIER)
	await physics_ticks(runner, 6)
	run._use()
	await _finish(runner, run.talk)
	assert_bool(run._close.current).is_false()
	assert_bool(run.hull.is_discovered()).is_true()
	assert_bool(run.days.pages.written.has(DayPages.REPAIRS)).is_true()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.hull.is_discovered()).is_true()
	assert_int(run.hull.repairs.loose).is_equal(2)
	assert_bool(run.hull.is_repaired()).is_false()
	assert_bool(run.days.pages.written.has(DayPages.BOAT)).is_false()
	# Choose the seam first, even though the first visible break is timber.
	run._use()
	for step: int in 20:
		if run.talk.choices_waiting() > 0:
			break
		run.talk.press()
		await physics_ticks(runner, 2)
	assert_int(run.talk.choices_waiting()).is_greater(2)
	run.talk.move_choice(1)
	run.talk.press()
	await _finish(runner, run.talk)
	assert_int(run.hull.repairs.seen).is_equal(2)
	assert_int(run._interest).is_equal(1)
	assert_bool(run.days.pages.written.has(DayPages.LEADS[1])).is_true()
	assert_bool(run.days.pages.written.has(DayPages.LEADS[0])).is_false()
	run._use()
	assert_bool(run._load_checkpoint()).is_true()
	assert_int(run.hull.repairs.fitted).is_equal(2)
	assert_int(run.hull.repairs.loose).is_zero()
	assert_bool(run.parts.caulk.visible).is_true()
	assert_bool(run.hull.is_repaired()).is_false()
	# Resume in the gap between the lens handing back control and the bite.
	run._gull_seen = true
	run._save()
	run._gull_seen = false
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run._gull_seen).is_true()
	await physics_ticks(runner, 3)
	assert_bool(run.days.pages.written.has(DayPages.LEADS[0])).is_true()
	assert_bool(run.wreck.fed).is_false()
	# Exercise the other branch after the horn. Missing the glass must
	# still put a visible object in the world, without a save/reload.
	run.stage = run.Stage.HORN
	run.shoal.settle(false)
	run._place(run._outbound[2])
	await physics_ticks(runner, 5)
	assert_int(run.stage).is_equal(run.Stage.HORN)
	assert_bool(run.talk.is_active()).is_true()
	for tick: int in 30:
		if run.talk.choices_waiting() > 0:
			break
		run.talk.press()
		await physics_ticks(runner, 2)
	run.talk.move_choice(1)
	run.talk.press()
	await _finish(runner, run.talk)
	assert_bool(run.shoal.lantern.visible).is_true()
	assert_int(run.stage).is_equal(run.Stage.BEACH)
	assert_bool(run.viewing).is_false()
	# The new cooking station must win over nearby Clem and resume from the same board.
	run._place(run.lunch.pot + Vector3.LEFT)
	await physics_ticks(runner, 12)
	run._rejoin(run.player.global_position + Vector3.BACK)
	assert_bool(run.player.toolbar.add(ItemInstance.new(NetFishing.HERRING))).is_true()
	run._use()
	assert_bool(run.lunch.attending()).is_true()
	if not run.lunch.attending():
		return
	assert_bool(run.lunch.meal.place(NetFishing.HERRING, &"board")).is_true()
	run.lunch.station.stand_up()
	await physics_ticks(runner, 3)
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.apiary.lit).is_true()
	assert_bool(run.lunch.simmering).is_true()
	assert_object(run.lunch.meal.on_board).is_same(NetFishing.HERRING)
	assert_int(run.hull.repairs.fitted).is_equal(2)
	run._place(run.lunch.pot + Vector3.LEFT)
	await physics_ticks(runner, 10)
	run._use()
	assert_bool(run.lunch.attending()).is_true()
	if run.lunch.attending():
		run.lunch.station.stand_up()

	# Walk in without asking. Coming back from behind the guardian must not
	# rewind the twins to the film marks or restart their conversation.
	run._downhill = true
	run._place(run.wood.stick_at() + Vector3.LEFT * .8)
	await physics_ticks(runner, 10)
	assert_int(run._trip).is_equal(run.Trip.GLADE)
	assert_bool(run.wood.give()).is_true()
	assert_bool(run.wood.revealed).is_false()
	run._place(run.wood.centre + Vector3(3.0, .4, 1.5))
	await physics_ticks(runner, 24)
	assert_bool(run.wood.filming).is_true()
	assert_bool(run.wood.active()).is_false()
	assert_bool(run.lunch.net_available).is_false()
	run._input(back)
	assert_bool(run.wood.active()).is_true()
	assert_bool(run.wood.revealed).is_true()
	assert_bool(run.player.controls_enabled).is_true()
	run._place(run.lunch.pot + Vector3.LEFT)
	await physics_ticks(runner, 5)
	assert_bool(run.wood.active()).is_false()
	run._save()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.wood.revealed).is_true()
	assert_bool(run.wood._select_stick()).is_true()
	var companion := run.wood.centre + Vector3(4.5, 0, 1.2)
	run._rejoin(companion)
	run._place(run.wood.centre + Vector3(2.8, .4, 1.6))
	await physics_ticks(runner, 24)
	assert_bool(run.wood.active()).is_true()
	assert_bool(run.talk.is_active()).is_false()
	assert_float(run.player.global_position.x).is_greater(run.wood.centre.x)
	assert_float(run.clem.global_position.distance_to(companion)).is_less(2.5)
	run._place(run.lunch.pot + Vector3.LEFT)
	await physics_ticks(runner, 4)
	assert_bool(run.wood.active()).is_false()
	assert_bool(run.player.controls_enabled).is_true()
	# Win on returning. Skipping the recovery must still leave the net for
	# the player to take, and skipping the goodbye must release both twins.
	run._place(run.wood.centre + Vector3(2.8, .4, 1.6))
	await physics_ticks(runner, 24)
	assert_bool(run.wood.active()).is_true()
	run.wood.enemy.felled.emit()
	run._wood_frame(2.0)
	run._wood_frame(.05)
	assert_object(run._after).is_not_null()
	run._input(back)
	assert_bool(run.lunch.net_available).is_true()
	assert_bool(run.lunch.net_taken).is_false()
	run._place(run.lunch.net + Vector3.LEFT * .5 + Vector3.UP * .1)
	run.lunch.use()
	await physics_ticks(runner, 20)
	assert_bool(run.lunch.net_taken).is_true()
	assert_object(run._after).is_not_null()
	run._input(back)
	assert_bool(run.player.controls_enabled).is_true()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.lunch.net_taken).is_true()
	await physics_ticks(runner, 5)
	assert_object(run._after).is_null()
	run._place(run.lunch.pot + Vector3.LEFT)
	run._downhill = false

	# The outing lends Clem to the twins, even when the village wouldn't
	# send them. Board by the normal interaction, including after a reload.
	await physics_ticks(runner, 3)
	var kit := run.hull.repairs
	for slot: int in kit.PARTS.size():
		kit.inspect(slot)
		kit.gather(kit.PARTS[slot])
		kit.fit(slot)
	run.hull._refresh()
	run.parts.refresh(kit.fitted)
	run._place(DayRowing.WEST_PIER)
	await physics_ticks(runner, 4)
	run._rejoin(run._outbound[2])
	run._use()
	assert_bool(run.rowing.aboard).is_true()
	assert_bool(run.rowing.boat.controls_enabled).is_true()
	assert_bool(run._hud.rowing).is_true()
	assert_bool(run.rowing._clem.visible).is_true()
	assert_bool(run.clem.is_present()).is_false()
	assert_bool(run.days.pages.written.has(DayPages.AFLOAT)).is_true()
	assert_bool(run._pulled).is_false()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.rowing._clem.visible).is_true()
	assert_bool(run._pulled).is_false()
	# A real stroke finishes the lesson. Recovering and taking the oars
	# again must not repeat it or send the old lights quest to the book.
	for tick: int in 180:
		run.rowing.boat.row(1.0, 0.0, 1.0 / 60.0)
		if run._pulled:
			break
	assert_bool(run._pulled).is_true()
	run.rowing.boat.global_position = DayRowing.VILLAGE
	assert_bool(run.rowing.can_land()).is_false()
	run.rowing.boat.global_position = run.RINGS
	run._at_sea(0.1)
	assert_bool(run.book.visited).is_false()
	run.rowing.recover()
	run._arrive()
	assert_bool(run._hud.rowing).is_false()
	assert_bool(run.clem.is_present()).is_true()
	run._use()
	assert_bool(run.rowing.aboard).is_true()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run._pulled).is_true()
	assert_bool(run.days.mate.along).is_true()
	# The introduction has a sand landing. Both twins need ground and a way back.
	run.rowing.boat.global_position = DayRowing.ISLAND_BERTH
	assert_bool(run._action().is_empty()).is_false()
	run._use()
	assert_bool(run.rowing.at_island()).is_true()
	await physics_ticks(runner, 12)
	assert_bool(run.player.is_on_floor()).is_true()
	assert_bool(run.world.swimmer.is_swimming()).is_false()
	for feet: Vector3 in [run.player.global_position, run.clem.global_position]:
		var probe := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.2,
				feet - Vector3.UP * 0.18, IslandPiece.SOLID_LAYER)
		assert_bool(run.world.get_world_3d().direct_space_state.intersect_ray(probe).is_empty()).is_false()
	# The player can stay beside the boat. Clem has a route without needing a leader.
	var landing := run.player.global_position
	var start := run.clem.global_position
	await physics_ticks(runner, 160)
	assert_float(run.clem.global_position.distance_to(start)).is_greater(0.6)
	var purse := Game.pockets.coins
	run._place(run.strand.WRECK_FIND + Vector3.UP * 0.08)
	await physics_ticks(runner, 8)
	assert_int(Game.pockets.coins).is_equal(purse + 1)
	assert_bool(run.days.pages.written.has(DayPages.TIDEGLASS)).is_true()
	assert_bool(run._load_checkpoint()).is_true()
	run._place(run.strand.WRECK_FIND + Vector3.UP * 0.08)
	await physics_ticks(runner, 8)
	assert_int(Game.pockets.coins).is_equal(purse + 1)
	assert_bool(run.days.pages.written.has(DayPages.TIDEGLASS)).is_true()
	# The landing and the lamp overlap the reach of the oars.
	run._place(run.Shoal.REST + Vector3(0.0, 0.18, -0.75))
	await physics_ticks(runner, 14)
	# Saving beside it and visiting again leaves a recoverable lantern.
	run._save()
	assert_bool(run._load_checkpoint()).is_true()
	await physics_ticks(runner, 6)
	assert_str(run._action()).is_equal(run.INSPECT)
	# With a packed toolbar the find must remain available for a retry.
	var packed := run.player.toolbar.to_dict()
	var filler := Item.new()
	filler.id = &"test_filler"
	filler.stacks = false
	for i: int in Toolbar.SLOT_COUNT:
		if not run.player.toolbar.put_by(ItemInstance.new(filler)):
			break
	run._use()
	assert_object(run._movie).is_null()
	assert_bool(run._recovered()).is_false()
	assert_bool(run.shoal.lantern.visible).is_true()
	run.player.toolbar.restore(packed)
	run._use()
	assert_bool(run.player.controls_enabled).is_false()
	assert_bool(run._hud.visible).is_false()
	assert_bool(run.shoal.lantern.visible).is_false()
	assert_bool(run._recovered()).is_false()
	await physics_ticks(runner, 3)
	# The film must wait for a real choice. Skipping from the picker
	# should return the twins to the find and leave boarding up to us.
	var movie := run._movie
	movie._process(movie.LENGTH)
	assert_bool(movie.talk.choices_waiting() > 0).is_true()
	movie._process(movie.LENGTH)
	assert_bool(run._recovered()).is_false()
	assert_bool(run.player.controls_enabled).is_false()
	var move_reply := InputEventAction.new()
	move_reply.action = &"ui_down"
	move_reply.pressed = true
	var first_reply := movie.talk.selected_choice()
	run._input(move_reply)
	assert_int(movie.talk.selected_choice()).is_not_equal(first_reply)
	var skip := InputEventAction.new()
	skip.action = &"skip_cutscene"
	skip.pressed = true
	run._input(skip)
	await physics_ticks(runner, 8)
	assert_bool(run.player.controls_enabled).is_true()
	assert_bool(run._hud.visible).is_true()
	assert_bool(run.player.is_on_floor()).is_true()
	assert_bool(run._recovered()).is_true()
	assert_bool(run._lead().is_empty()).is_false()
	assert_bool(run.rowing.can_board()).is_false()
	assert_float(run.player.global_position.distance_to(run.Shoal.REST)).is_less(2.05)
	assert_bool(Game.pockets.has(DayPages.BRASS)).is_false()
	assert_bool(run.player.toolbar.has_item(run.BRASS_LANTERN.id)).is_true()
	assert_bool(run._beside_clem()).is_true()
	assert_bool(run.book.unread).is_true()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run._recovered()).is_true()
	assert_float(run.player.global_position.distance_to(run.Shoal.REST)).is_less(2.05)
	assert_bool(run.shoal.lantern.visible).is_false()
	assert_bool(run.shoal._shade.visible).is_false()
	assert_str(run._action()).is_not_equal(run.INSPECT)
	assert_bool(run.player.toolbar.has_item(run.BRASS_LANTERN.id)).is_true()
	assert_int(Bag.carried(run.player, run.BRASS_LANTERN.id)).is_equal(1)
	# Wait together at the find. Walking to the oars still lets us board.
	run.strand.pause = 0.0
	run._ramble(0.1)
	assert_bool(run._walker.is_walking).is_false()
	assert_bool(run._beside_clem()).is_true()
	assert_bool(run.rowing.can_board()).is_false()
	run._place(landing)
	await physics_ticks(runner, 6)
	assert_bool(run.rowing.can_board()).is_true()
	run._use()
	assert_bool(run.rowing.aboard).is_true()
	assert_bool(run._homeward).is_true()
	assert_bool(run.player.toolbar.has_item(run.BRASS_LANTERN.id)).is_true()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run._homeward).is_true()
	assert_bool(run.rowing._clem.visible).is_true()
	await physics_ticks(runner, 3)
	run.rowing.boat.global_position = DayRowing.ISLAND_BERTH
	assert_bool(run.rowing.land()).is_true()
	assert_bool(run.player.toolbar.has_item(run.BRASS_LANTERN.id)).is_true()
	# The button and its prompt must travel with the nest when the shore changes.
	run._place(run.gull.nest_site.global_position + Vector3.UP * 0.1)
	var found := run.home.finds._near()
	assert_object(found).is_not_null()
	if found:
		assert_str(found.id).is_equal("crab_button")
	run._place(landing)
	await physics_ticks(runner, 4)
	run._use()
	assert_bool(run.rowing.aboard).is_true()
	# A long search cannot spend the homecoming sunset. The journal
	# pause must also win over a fast crossing.
	var clock := run.days.clock
	var before_return := clock.total
	clock.tick(run._opening_step(3600.0))
	assert_float(clock.total).is_greater(before_return)
	assert_int(clock.minutes()).is_less(run.BELL)
	var afternoon := clock.total
	clock.pause(self)
	clock.tick(run._opening_step(5.0))
	assert_float(clock.total).is_equal(afternoon)
	clock.resume(self)
	var leg_start := DayRowing.ISLAND_BERTH
	for finish: Vector3 in [Vector3(-46,0,-31),Vector3(-11,0,-38),Vector3(9,0,-25),
			Vector3(33,0,-5),DayRowing.VILLAGE]:
		for i: int in 80:
			var sample := leg_start.lerp(finish, (i+1)/80.)
			if not run.rowing._safe(sample):
				fail("Channel blocked at %s" % sample)
				break
		leg_start = finish
	run.rowing.boat.global_position = DayRowing.VILLAGE + Vector3.FORWARD * 5.
	clock.tick(run._opening_step(5.0))
	assert_float(clock.total).is_greater(afternoon)
	var close_to_home := clock.total
	run.rowing.boat.global_position = DayRowing.ISLAND_BERTH
	clock.tick(run._opening_step(5.0))
	assert_float(clock.total).is_greater_equal(close_to_home)
	run.rowing.boat.global_position = DayRowing.VILLAGE + Vector3.FORWARD * 5.
	run._save()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.rowing.near_village()).is_true()
	var chase := run.rowing.get_node(^"Camera") as FollowCamera
	var opening := DialogueLibrary.find(&"opening_cinematic")
	var route_before := opening.sections.duplicate()
	var original := run.world.get_world_3d().environment
	var port := run.rowing.boat.get_node(^"OarPort") as Node3D
	var starboard := run.rowing.boat.get_node(^"OarStarboard") as Node3D
	var locks: Array[Vector3] = [port.position, starboard.position]
	run._use()
	assert_object(run._dock).is_not_null()
	assert_int(clock.minutes()).is_equal(run.BELL)
	assert_bool(clock.is_paused()).is_true()
	run._play_landing(6.5)
	run._play_landing(5.)
	await physics_ticks(runner, 4)
	assert_bool(run.talk.is_cutscene()).is_true()
	# A new trip must still have the oars on their pivots and its own daylight.
	assert_bool(port.position.is_equal_approx(locks[0])).is_true()
	assert_bool(starboard.position.is_equal_approx(locks[1])).is_true()
	assert_object(chase.environment).is_null()
	assert_bool(run.world.get_world_3d().environment == original).is_true()
	var replied := false
	for tick: int in 80:
		if not run.talk.is_active():
			break
		run.talk.skip()
		if run.talk.choices_waiting() > 1:
			replied = true
		run.talk.press()
		await physics_ticks(runner, 2)
	await physics_ticks(runner, 6)
	assert_bool(replied).is_true()
	assert_dict(opening.sections).is_equal(route_before)
	assert_bool(run._bell).is_true()
	assert_bool(run.rowing.at_village()).is_true()
	assert_bool(run.player.controls_enabled).is_true()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run._bell).is_true()
	assert_bool(run.rowing.at_village()).is_true()
	assert_bool(run.days.pages.written.has(DayPages.TESS)).is_true()
	assert_int(Bag.carried(run.player, run.BRASS_LANTERN.id)).is_equal(1)

	# A pending presentation must not move a dry checkpoint to the bay.
	var jetty: Vector3 = run.safe
	run._prizes.append(&"moon_shell")
	run._save()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run._prizes.has(&"moon_shell")).is_true()
	assert_float(run.player.global_position.distance_to(jetty)).is_less(0.05)
	# A seabed contact saved just after a dive must still recover to shore.
	run.safe = run.reef.chest.global_position
	run._save()
	var saved_feet: Array = run.book.resume()["feet"]
	var saved_height: float = saved_feet[1]
	assert_float(saved_height).is_less(run.world.sea.global_position.y)
	assert_bool(run._load_checkpoint()).is_true()
	assert_float(run.player.global_position.y).is_greater(run.world.sea.global_position.y)
	# The supper bell remains recorded, but must no longer hold the next day.
	run.morning = true
	run.safe = jetty
	run._save()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.morning).is_true()
	var dawn: float = run.days.clock.total
	run.days.clock.tick(1.0)
	assert_float(run.days.clock.total).is_greater(dawn)
	run.days.go_to(23 * 60)
	run._save()
	assert_bool(run._load_checkpoint()).is_true()
	assert_bool(run.days.village.is_indoors(RowingMate.WHO)).is_true()
	assert_bool(run.clem.is_present()).is_false()
	var passage: Tideglass
	for child: Node in run.glass_trail.get_children():
		if child is Tideglass and (child as Tideglass).found_flag == &"home_tideglass_passage":
			passage = child as Tideglass
	assert_object(passage).is_not_null()
	if passage == null:
		return
	run._place(passage.global_position + Vector3.UP * (Tideglass.HOVER - ReefSwimmer.MIDDLE))
	run.world.swimmer.begin_under(Vector3.FORWARD)
	passage._physics_process(0.0)
	assert_bool(Game.dialogue.is_set(passage.found_flag)).is_true()
	run.world.swimmer.let_go()


func _finish(runner: GdUnitSceneRunner, talk: Conversation) -> void:
	for tick: int in 220:
		if not talk.is_active():
			break
		talk.press()
		await physics_ticks(runner, 2)
	await physics_ticks(runner, 3)
	assert_bool(talk.is_active()).is_false()


func _check_dive(run: Film.Morning) -> void:
	var reef := run.reef
	var space := run.world.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var body := SphereShape3D.new()
	body.radius = ReefSwimmer.SWIM_RADIUS
	query.shape = body
	query.exclude = [run.player.get_rid()]
	query.collision_mask = IslandPiece.SOLID_LAYER
	var previous := Vector3.ZERO
	var cache := BayFrame.seen(reef.chest.global_position)
	var steps := ceili((cache.x - 10.0) / 0.25)
	for i: int in steps + 1:
		var x := lerpf(10.0, cache.x, i / float(steps))
		var z := lerpf(reef.Passage.channel(x), cache.y, smoothstep(23.0, cache.x, x))
		var point := reef._floor_at(Vector2(x, z)) + Vector3.UP * 1.28
		query.transform = Transform3D(Basis.IDENTITY, point)
		if i > 0:
			query.motion = previous - point
			assert_float(space.cast_motion(query)[0]).is_equal(1.0)
			query.motion = Vector3.ZERO
			assert_bool(space.intersect_shape(query).is_empty()).is_true()
		if x >= 14.0:
			assert_bool(reef._open_above(point)).is_false()
		elif i == 0:
			assert_bool(reef._open_above(point)).is_true()
		previous = point
