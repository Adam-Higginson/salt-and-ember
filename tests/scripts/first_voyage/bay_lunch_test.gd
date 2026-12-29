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
	assert_int(gear.size()).is_equal(had - 1)
	lunch._process(Lunch.STOCK.amount * 0.5)
	var simmering: Dictionary = lunch.snapshot()
	lunch.restore({})
	lunch.restore(simmering)
	assert_bool(lunch.net_taken).is_true()
	assert_bool(lunch.simmering).is_true()
	lunch._process(Lunch.STOCK.amount * 0.5)
	var swimmer: ReefSwimmer = run.world.swimmer
	var ordinary: float = swimmer._breath_lasts()
	player.stamina.spend(0.5)
	lunch.use()
	assert_float(player.stamina.left).is_equal(1.0)
	var fed: float = swimmer._breath_lasts()
	assert_float(fed).is_greater(ordinary)
	var served: Dictionary = lunch.snapshot()
	lunch.restore(simmering)
	assert_float(swimmer._breath_lasts()).is_equal(ordinary)
	lunch.restore(served)
	assert_float(swimmer._breath_lasts()).is_equal(fed)
	lunch.set_supper(true)
	assert_float(swimmer._breath_lasts()).is_equal(ordinary)
	lunch.restore(served)
	assert_float(swimmer._breath_lasts()).is_equal(ordinary)
	assert_bool(lunch.cooked).is_true()
	assert_str(lunch.action()).is_empty()
	assert_int(gear.size()).is_equal(had - 1)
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
