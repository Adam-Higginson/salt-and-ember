extends MooringSuite
## The well behind the Maw, and what a save keeps of the fight at the foot of it.
## The fight itself is played in tests/scripts/gullet/gullet_test.gd.

const Notes = preload("res://scripts/reading/voyage_notes.gd")


func test_the_well_takes_you_down_and_brings_you_back_to_the_way_out() -> void:
	await open("swallow")
	# Nobody gets by it.
	await walk_to_3d(runner, player, in_space("nest", Nest.WAY_OUT), 400, 0.5)
	assert_bool(await walk_to_3d(runner, player, Vector3(-19.5, 0, 101.7), 150, 0.4)).is_false()
	if not await go_to([in_space("nest", Nest.WAY_OUT + Vector3(-1, 0, 0)), in_space("nest", Nest.WAY_DOWN)], "the other end") or not await ride_down():
		return
	assert_str(trial.space).is_equal("gullet")
	if not await meet_it():
		return
	assert_bool(trial.done("gullet_met")).is_true()
	assert_bool(trial.done("nest")).is_false()
	var xp: int = Game.crafts.xp(Crafts.COMBAT)
	# It counts from when the last iron comes off, not from when it has finished dying.
	deep().gullet.won.emit(1.0)
	assert_bool(trial.done("nest")).is_true()
	lay_it_to_rest()
	assert_int(Game.crafts.xp(Crafts.COMBAT)).is_greater(xp)
	assert_bool(trial.done("nest")).is_true()
	assert_bool(Game.dialogue.is_set(Notes.UNREAD[Notes.GULLET])).is_true()
	# Read it, and it stays read.
	Game.dialogue.clear(Notes.UNREAD[Notes.GULLET])
	assert_bool(trial.done("gullet_page_read")).is_true()
	# Once, however often it is told.
	xp = Game.crafts.xp(Crafts.COMBAT)
	deep().gullet.beaten.emit(1.0)
	assert_int(Game.crafts.xp(Crafts.COMBAT)).is_equal(xp)
	if not await ride_up():
		return
	assert_bool(await go_to([in_space("nest", Nest.WAY_DOWN), in_space("nest", Nest.WAY_OUT),
			Vector3(-19, 0, 101.7), Vector3(-22.5, 0, 101.4)], "the chamber")).is_true()
	assert_float(furthest).override_failure_message("moved %.2f at %s" % [furthest, furthest_at]).is_less(0.6)


func test_a_torn_plate_stays_torn_and_it_takes_up_where_it_was() -> void:
	await open("gullet")
	trial.flags["gullet_right"] = true
	deep().restore()
	assert_bool(deep().gullet.body.plates[1].is_torn).is_true()
	assert_bool(deep().gullet.body.plates[0].is_torn).is_false()
	assert_bool(deep().is_fighting()).is_false()
	if not await meet_it():
		return
	assert_int(deep().gullet.part).is_equal(2)
	assert_bool(deep().gullet.body.plates[1].is_torn).is_true()


func test_what_stirs_below_shows_itself_once_and_touches_nobody() -> void:
	await open("keeper")
	for key: String in [Crossing.BEATEN, "launcher"]:
		trial.flags[key] = true
	var hearts: Hearts = (player.get_node(^"Duellist") as Duellist).hearts
	var had: int = hearts.halves
	place_player_3d(runner, Vector3(31, -2.5, 85.0))
	assert_bool(await until(func() -> bool: return _shadow() != null, "the shadow", 200)).is_true()
	assert_bool(await until(func() -> bool: return _shadow() == null, "it to go", 500)).is_true()
	await physics_ticks(runner, 150)
	assert_object(_shadow()).is_null()
	assert_int(hearts.halves).is_equal(had)


func _shadow() -> Node:
	return trial.spaces["crossing"].get_node_or_null(^"Underneath")
