extends GameTestSuite

const IslandRun = preload("res://scripts/first_voyage/island.gd")
const Lunch = preload("res://scripts/first_voyage/bay_lunch.gd")
const Wreck = preload("res://scripts/first_voyage/bay_wreck.gd")


func test_lunch_uses_a_real_catch_and_survives_loading_while_simmering() -> void:
	var run := IslandRun.new()
	run.continue_voyage = false
	run.book.prefix = "user://lunch_test_%d" % OS.get_process_id()
	auto_free(run)
	var runner: GdUnitSceneRunner = scene_runner(run)
	hold_islanders_still(run.world)
	await physics_ticks(runner, 6)
	var lunch := Lunch.new()
	run.world.add_child(lunch)
	lunch.setup(run.world, run.player)
	var wreck := Wreck.new()
	run.world.add_child(wreck)
	wreck.setup(run.world, run.player)
	var player: Player3D = run.player
	var gear: Toolbar = player.toolbar
	run._place(lunch.pot + Vector3.UP)
	lunch.use()
	assert_bool(lunch.learned).is_true()
	assert_bool(lunch.simmering).is_false()
	run._place(lunch.net + Vector3.UP)
	lunch.use()
	assert_bool(gear.has_tool(NetFishing.TOOL.id)).is_true()
	var net := run.world.get_node(^"NetFishing") as NetFishing
	run._place(lunch.fishing - Vector3(BayFrame.RIGHT.x, 0, BayFrame.RIGHT.y) * NetFishing.AHEAD)
	player.face_towards(lunch.fishing)
	assert_bool(net.is_by_water()).is_true()
	net.is_ready = true
	assert_bool(net.highlights(lunch._shoal)).is_true()
	assert_str(lunch.fishing_goal()).is_not_empty()
	assert_str(lunch.hint()).is_empty()
	var before_catch: Dictionary = lunch.snapshot()
	net.scoop()
	net._physics_process(NetFishing.DIPS * 0.5)
	lunch.restore(before_catch)
	net._physics_process(NetFishing.SECONDS + NetFishing.ADMIRE)
	assert_bool(gear.has_item(NetFishing.HERRING.id)).is_false()
	assert_bool(lunch.caught).is_false()
	net.scoop()
	# Only advance the net's wind-up and handoff, not an entire island day.
	net._physics_process(NetFishing.SECONDS + NetFishing.ADMIRE)
	await physics_ticks(runner, 3)
	assert_bool(lunch.caught).is_true()
	assert_bool(gear.has_item(NetFishing.HERRING.id)).is_true()
	var had: int = gear.size()
	run._place(lunch.pot + Vector3.UP)
	lunch.use()
	assert_bool(lunch.simmering).is_true()
	assert_int(gear.size()).is_equal(had)
	# Selecting is reversible. Even a second press only places the catch.
	var station: Lunch.Station = lunch.station
	station._process(0.5)
	var fish: Vector2 = station.camera.unproject_position(station.to_global(station._centre(station.slot_for(NetFishing.HERRING))))
	var motion := InputEventMouseMotion.new()
	motion.position = fish
	station._input(motion)
	assert_object(station._held).is_null()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = fish
	click.pressed = true
	station._input(click)
	click.pressed = false
	station._input(click)
	assert_object(station._held).is_same(NetFishing.HERRING)
	assert_object(lunch.meal.on_board).is_null()
	assert_bool((lunch.meal as Lunch.Broth).fish_added).is_false()
	var board_at: Vector2 = station.camera.unproject_position(station.to_global(Lunch.Station.Board.CHOP))
	click.position = board_at
	click.pressed = true
	station._input(click)
	click.pressed = false
	station._input(click)
	assert_int(gear.size()).is_equal(had - 1)
	assert_object(lunch.meal.on_board).is_same(NetFishing.HERRING)
	assert_int((lunch.meal as Lunch.Broth).cuts).is_equal(0)
	station.use()
	station._cancel_pick()
	assert_object(lunch.meal.on_board).is_same(NetFishing.HERRING)
	station._process(0.5)
	click.pressed = true
	station._input(click)
	motion.position = station.camera.unproject_position(station.to_global(Lunch.Station.Board.TRAY))
	station._input(motion)
	click.position = motion.position
	click.pressed = false
	station._input(click)
	assert_object(lunch.meal.on_board).is_null()
	assert_int((lunch.meal as Lunch.Broth).cuts).is_equal(0)
	assert_bool(lunch.meal.place(NetFishing.HERRING, &"board")).is_true()
	station._choose(station.slot_for(NetFishing.HERRING))
	station._tool()
	station._process(0.55)
	assert_int((lunch.meal as Lunch.Broth).cuts).is_zero()
	click.pressed = true
	station._input(click)
	motion.relative = Vector2.DOWN * station.get_viewport().get_visible_rect().size.y * 0.25
	station._input(motion)
	click.pressed = false
	station._input(click)
	station._process(0.4)
	assert_int((lunch.meal as Lunch.Broth).cuts).is_equal(1)
	station._process(0.4)
	station._choose(Lunch.Station.Focus.JUG)
	station.use()
	station.use()
	station._process(0.6)
	assert_float(lunch.meal.water).is_zero()
	click.pressed = true
	station._input(click)
	motion.relative = Vector2.LEFT * station.get_viewport().get_visible_rect().size.y * 0.18
	station._input(motion)
	# Drive the gradual tilt at normal frame intervals.
	for frame: int in 24:
		station._process(1.0 / 60.0)
	click.pressed = false
	station._input(click)
	var partial: float = lunch.meal.water
	assert_float(partial).is_greater(0.0)
	station._process(0.25)
	assert_float(lunch.meal.water).is_equal(partial)
	station._finish_gesture()
	for i: int in int(Lunch.Broth.CUTS.amount):
		lunch.meal.slice(NetFishing.HERRING)
	lunch.meal.pour(1.0)
	(lunch.meal as Lunch.Broth).slide_in()
	lunch._process(Lunch.STOCK.amount * 0.5)
	lunch.station.stand_up()
	var simmering: Dictionary = lunch.snapshot()
	lunch.restore({})
	lunch.restore(simmering)
	var room: Dictionary = gear.to_dict()
	for slot: int in Toolbar.SLOT_COUNT:
		if not gear.is_full():
			var full := ItemInstance.new(preload("res://data/items/flask.tres"))
			full.contents.add_item(ItemInstance.new(Lunch.Broth.STOCK.result))
			gear.add(full)
	assert_bool(gear.is_full()).is_true()
	assert_bool(Lunch.Broth.can_pack(gear)).is_false()
	assert_str(lunch.use()).is_not_empty()
	assert_bool(lunch.attending()).is_false()
	assert_bool(lunch.simmering).is_true()
	gear.restore(room)
	lunch.use()
	assert_bool(lunch.net_taken).is_true()
	assert_bool(lunch.simmering).is_true()
	lunch._process(Lunch.STOCK.amount * 0.5)
	var swimmer: ReefSwimmer = run.world.swimmer
	var ordinary: float = swimmer._breath_lasts()
	player.stamina.spend(0.5)
	lunch.station.use()
	lunch.station.stand_up()
	assert_float(player.stamina.left).is_equal(0.5)
	assert_float(swimmer._breath_lasts()).is_equal(ordinary)
	assert_int(gear.size()).is_equal(had)
	var eater := player.get_node(^"Eater") as Eater
	var packed: Dictionary = lunch.snapshot()
	var hands: Dictionary = JSON.parse_string(JSON.stringify(gear.to_dict()))
	var stars: int = lunch.meal.stars
	var strength: int = (lunch.meal as Lunch.Broth).strength()
	gear.restore(hands)
	lunch.restore(packed)
	assert_bool(lunch.discoveries.has(&"stew")).is_true()
	assert_bool(eater.has_food_in_hand()).is_true()
	assert_int(eater.food_in_hand().quality).is_equal(stars)
	assert_int(eater.food_in_hand().strength).is_equal(strength)
	await physics_ticks(runner, 40)
	assert_bool(eater.begin()).is_true()
	eater.stop()
	assert_bool(eater.has_food_in_hand()).is_true()
	assert_float(swimmer._breath_lasts()).is_equal(ordinary)
	assert_bool(eater.begin()).is_true()
	eater._physics_process(eater.seconds)
	assert_bool(eater.has_food_in_hand()).is_false()
	assert_bool(eater.begin()).is_false()
	assert_float(player.stamina.left).is_equal(1.0)
	var fed: float = swimmer._breath_lasts()
	assert_float(fed).is_greater(ordinary)
	assert_float(fed).is_equal_approx(1.5 * ordinary, 0.001)
	var cheaper: float = swimmer.meal_swim_cost
	assert_float(cheaper).is_less(1.0)
	swimmer._tire_on_top(true, false, swimmer.feel.crawl_seconds * 0.25)
	assert_float(player.stamina.left).is_equal_approx(1.0 - 0.25 * cheaper, 0.001)
	player.stamina.refill()
	var previous: ReefSwimmer.State = swimmer.state
	swimmer.state = ReefSwimmer.State.UNDER
	swimmer.kicking = true
	swimmer._breathe(0.1 * swimmer.feel.kick_seconds * fed / swimmer.feel.breath_seconds)
	assert_float(player.stamina.left).is_equal_approx(1.0 - 0.1 * cheaper, 0.001)
	player.stamina.refill()
	swimmer.kicking = false
	swimmer._breathe(fed * 0.1)
	assert_float(player.stamina.left).is_equal_approx(0.9, 0.001)
	player.stamina.refill()
	swimmer.state = previous
	assert_float(player.stamina.meal_recovery).is_equal(1.0)
	assert_float(lunch.seconds_left).is_equal(300.0)
	lunch._process(100.0)
	var served: Dictionary = lunch.snapshot()
	lunch.restore(simmering)
	assert_float(swimmer._breath_lasts()).is_equal(ordinary)
	assert_float(swimmer.meal_swim_cost).is_equal(1.0)
	lunch.restore(served)
	assert_float(swimmer.meal_swim_cost).is_equal(cheaper)
	assert_float(swimmer._breath_lasts()).is_equal(fed)
	assert_float(lunch.seconds_left).is_equal(200.0)
	lunch._process(199.0)
	assert_float(swimmer._breath_lasts()).is_equal(fed)
	lunch._process(1.0)
	assert_float(swimmer._breath_lasts()).is_equal(ordinary)
	lunch.restore(lunch.snapshot())
	assert_float(swimmer._breath_lasts()).is_equal(ordinary)
	assert_float(swimmer.meal_swim_cost).is_equal(1.0)
	assert_bool(lunch.cooked).is_true()
	assert_int(gear.size()).is_equal(had)
	var catch_gear: Dictionary = gear.to_dict()
	while lunch._fish_slot() >= 0:
		gear.take_item(lunch._fish_slot())
	assert_str(lunch.action()).is_empty()
	gear.restore(catch_gear)
	# A second actual catch can simmer alongside the first meal's benefit.
	lunch.restore(served)
	gear.add(ItemInstance.new(NetFishing.HERRING))
	assert_str(lunch.action()).is_not_empty()
	lunch.use()
	assert_bool(lunch.attending()).is_true()
	lunch.meal.pour(0.45)
	lunch.station.stand_up()
	lunch.restore(lunch.snapshot())
	assert_bool(lunch.cooked).is_true()
	assert_bool(lunch.simmering).is_true()
	assert_float(lunch.meal.water).is_equal_approx(0.45, 0.001)
	lunch.use()
	(lunch.meal as Lunch.Broth).slide_in()
	lunch.meal.pour(1.0)
	lunch._process(Lunch.STOCK.amount)
	lunch.station._next_step()
	lunch.station.use()
	lunch.station.stand_up()
	assert_float(lunch.seconds_left).is_equal(200.0)
	assert_bool(eater.begin()).is_true()
	eater._physics_process(eater.seconds)
	assert_float(lunch.seconds_left).is_equal(300.0)
	assert_float(swimmer.meal_swim_cost).is_equal(1.0)
	assert_float(player.stamina.meal_recovery).is_greater(1.0)
	assert_int(gear.size()).is_equal(had)
	# Replay the same checkpoint with the other preparations. Restoring soup
	# must not pay out another heal, even after taking more damage.
	var hearts: Hearts = (player.get_node(^"Duellist") as Duellist).hearts
	hearts.hurt(4)
	var hurt: int = hearts.halves
	for cuts: int in [0, 1]:
		var pot := Lunch.Broth.new()
		for step: int in cuts:
			pot.cut()
		pot.pour(1.0)
		pot.slide_in()
		pot.pan.tick(Lunch.STOCK.amount)
		lunch.restore({"simmering": true, "meal": pot.snapshot()})
		lunch._pack()
		assert_int(hearts.halves).is_equal(hurt)
		assert_float(swimmer._breath_lasts()).is_equal(ordinary)
		assert_bool(eater.begin()).is_true()
		eater._physics_process(eater.seconds)
		assert_float(swimmer._breath_lasts()).is_equal(fed)
		assert_float(swimmer.meal_swim_cost).is_equal(1.0)
		var saved: Dictionary = lunch.snapshot()
		if cuts == 0:
			# Stock extends both kinds of dive without giving stew's kick discount.
			swimmer.state = ReefSwimmer.State.UNDER
			swimmer.kicking = true
			swimmer._breathe(swimmer.feel.kick_seconds * 0.75)
			assert_float(player.stamina.left).is_equal_approx(0.5, 0.001)
			swimmer.kicking = false
			swimmer.state = previous
			player.stamina.refill()
			assert_int(hearts.halves).is_equal(hurt)
			lunch.restore(saved)
			assert_float(player.stamina.meal_recovery).is_greater(1.0)
			lunch._process(Lunch.BUFF_SECONDS)
			assert_float(player.stamina.meal_recovery).is_equal(1.0)
		else:
			assert_int(hearts.halves).is_greater(hurt)
			hearts.hurt()
			var remaining: int = hearts.halves
			lunch.restore(saved)
			assert_int(hearts.halves).is_equal(remaining)
			assert_float(player.stamina.meal_recovery).is_equal(1.0)
	lunch.restore(served)
	# Loading during the raised-net pose must cancel a pending handoff too.
	var before_load: int = gear.size()
	net._swing = NetFishing.DIPS
	net._dipped = true
	net._caught = 1
	lunch.restore(lunch.snapshot())
	net._physics_process(NetFishing.SECONDS + NetFishing.ADMIRE)
	assert_int(gear.size()).is_equal(before_load)
	# An unreachable fish must not monopolise the crab’s attention.
	var far: Smell = Smell.lay(run.world, wreck.guard.global_position + Vector3.RIGHT * (
			wreck.guard.leash + 0.1), ItemInstance.new(NetFishing.HERRING))
	assert_bool(wreck.guard._reachable_food(far)).is_false()
	# A throw from outside the patrol still works if the fish lands by the crab.
	Smell.lay(run.world, wreck.guard.global_position, ItemInstance.new(NetFishing.HERRING))
	await physics_ticks(runner, 5)
	assert_bool(wreck.fed).is_true()
	assert_bool(wreck.guard.is_eating()).is_true()

	# Reuse the island and the same station, changing only its menu.
	run._place(lunch.pot + Vector3.UP)
	lunch.menu = preload("res://data/cooking/garden.tres")
	lunch.restore({})
	gear.restore({})
	gear.add(ItemInstance.new(NetFishing.HERRING))
	for ingredient: Item in lunch.menu.ingredients:
		gear.add(ItemInstance.new(ingredient, 2))
	var supply: int = gear.size()
	lunch.use()
	assert_int(gear.size()).is_equal(supply)
	var garden := lunch.meal as Lunch.Recipes
	var spice: Item = preload("res://data/items/chilli.tres")
	for ingredient: Item in garden.solids:
		if ingredient == spice:
			continue
		assert_bool(garden.place(ingredient, &"board")).is_true()
		for step: int in garden.remaining(ingredient):
			garden.slice(ingredient)
		assert_bool(garden.place(ingredient, &"pot")).is_true()
	garden.pour(1)
	lunch._process(20)
	assert_str(String(garden.preparation())).is_equal("tomato_soup")
	lunch.station.stand_up()
	var plain: Dictionary = JSON.parse_string(JSON.stringify(lunch.snapshot()))
	lunch.restore(plain)
	lunch.use()
	assert_bool(lunch.meal.place(spice, &"pot")).is_true()
	lunch._process(10)
	assert_int(lunch.unread.size()).is_equal(2)
	assert_bool(lunch.learned).is_false()
	assert_bool(gear.has_item(NetFishing.HERRING.id)).is_true()
	var space: Dictionary = gear.to_dict()
	for index: int in Toolbar.SLOT_COUNT:
		if gear.is_full():
			break
		gear.add(ItemInstance.new(preload("res://data/items/saucepan.tres")))
	assert_bool(Lunch.Session.can_pack(gear)).is_false()
	var was_gold: bool = lunch.meal.golden()
	lunch._process(20)
	lunch._pack()
	assert_bool(lunch.meal.ready()).is_true()
	assert_bool(lunch.meal.golden()).is_equal(was_gold)
	gear.restore(space)
	var xp: int = Game.crafts.xp(Crafts.COOKING)
	lunch._pack()
	var paid: int = Game.crafts.xp(Crafts.COOKING)
	assert_int(paid).is_greater(xp)
	lunch._pack()
	assert_int(Game.crafts.xp(Crafts.COOKING)).is_equal(paid)
	lunch.station.stand_up()
	hands = JSON.parse_string(JSON.stringify(gear.to_dict()))
	packed = JSON.parse_string(JSON.stringify(lunch.snapshot()))
	gear.restore(hands)
	lunch.restore(packed)
	assert_str(String(eater.food_in_hand().item.id)).is_equal("spicy_tomato_soup")
	lunch._read(&"tomato_soup")
	assert_int(lunch.unread.size()).is_equal(1)
	assert_bool(lunch.unread.has(&"spicy_tomato_soup")).is_true()
	hearts.restore(2)
	assert_bool(eater.begin()).is_true()
	eater._physics_process(eater.seconds)
	assert_int(hearts.halves).is_greater(2)
	assert_float(lunch.seconds_left).is_zero()
	assert_float(swimmer._breath_lasts()).is_equal(ordinary)
