extends NightKeeperSuite
## Saving as Vale gets you out of the house (#880): you come back out of the same
## hiding place, and the way out leads to the climb.


func test_after_vale_calls_the_way_out_still_leads_to_the_climb() -> void:
	await open_house(&"vale", [], 1)
	assert_bool(await play_until(can_save, 25.0)).is_true()
	assert_int(night().cottage.house_night.hid_in).is_equal(1)
	await save_the_night_and_return()
	assert_int(night().cottage.house_night.hid_in).is_equal(1)
	# Out from under the bed, not up from the cellar.
	assert_bool(await play_until(can_save, 25.0)).is_true()
	assert_float(house().to_local(player().global_position).y).is_greater(2.0)
	player().global_position = house().to_global(Vector3(0.5, 0.1, -2.6))
	assert_bool(await play_until(func() -> bool:
		return night().cottage._leaving, 5.0)).is_true()
	Conversation.find(_world).play(&"out_of_nells", player())
	assert_bool(await play_until(func() -> bool:
		return night().part == Night.Part.REVEAL, 15.0)).is_true()
	assert_str(keeper().why_not()).is_not_empty()
	assert_bool(await play_until(func() -> bool:
		return night().part == Night.Part.RUN, 120.0)).is_true()
	assert_str(str(newest_mark().get("stage"))).is_equal(String(Checkpoint.CLIMB))
