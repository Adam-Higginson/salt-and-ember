extends MooringWalk
## Closing the game in every room on the way, and still getting to the end.


# Walking it all with every reload on top takes more than five minutes in the game.
func test_you_can_quit_in_every_room_and_still_finish(timeout: int = 900000) -> void:
	var path: String = "user://mooring_quits_%s_%d.cfg" % [
			OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	quits = true
	await open("saved", path)
	if not await walk_it_all():
		return
	assert_bool(trial.finished).is_true()
	assert_int(stops).is_equal(18)
