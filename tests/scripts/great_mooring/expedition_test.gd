extends MooringWalk
## The whole dungeon on foot, from the waterfall to the chain and back out.


# Five minutes in the game is not quite enough to walk it all.
func test_the_whole_mooring_on_foot(timeout: int = 600000) -> void:
	await open("falls")
	if not await walk_it_all():
		return
	assert_bool(trial.finished).is_true()
	# Nothing ever put the player somewhere: the hook is the fastest thing here.
	assert_float(furthest).override_failure_message(
			"Moved %.2f m in one tick at %s" % [furthest, furthest_at]).is_less(0.6)
